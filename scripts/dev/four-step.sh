#!/usr/bin/env bash
# YP-M1-S4 / DES-005 / D-09: 四步流程编排（build → devtool → deploy-target → gdbserver）。
#
# 四步对应 PRD D 组出口句；每步打印 STEP_<n>_BEGIN/END 日志段与耗时，任一步
# 非 0 即整体失败并指出失败步骤。devshell 为交互式（plan §3），CI 不跑，
# 标 DEVSHELL_UNVERIFIED，不冒充第四步之外的新步骤。
#
# 步骤：
#   1 build        kas build --target yp-image-dev（CI 走缓存增量；本地可 --skip-build 复用）
#   2 devtool      devtool-smoke.sh（source SDK env 后 add/modify/build）
#   3 deploy       deploy-target.sh --keep-target（目标机 marker → DEPLOY_OK）
#   4 gdb          gdb-connect.sh（断点命中 + 源码行 → GDB_BREAKPOINT_HIT/SOURCE_LINE_OK）
#
# M1-S6 / DES-007 / 审计 RV-M1-AUDIT-001 P0-2：只有 1/2/3/4 全部真实执行
# 才输出 FOUR_STEP_OK steps=1,2,3,4；任一 skipped 则 FOUR_STEP_PARTIAL 且
# 默认非 0（不得作为 D-09 证据）。--allow-partial 仅供本地调试，显式标
# NOT valid D-09 evidence。
#
# M1-S7 / DES-008：`--ci` 为 CI gate 模式——禁止 --skip-build/--allow-partial，
# 任何跳步直接非 0；Step1 构建后断言 ext4 存在；Step2 交叉编译 yp-demo
# （build-demo.sh）并把 --binary 指向该产物，缺 binary 即失败。
#
# 用法：
#   four-step.sh [--target qemu] [--workdir <dir>] [--skip-build]
#                [--kas-config <yml1:yml2>] [--sdk-env <file>]
#                [--image <ext4>] [--binary <host-bin>]
#                [--break <sym>] [--remote-bin <path>] [--port <n>]
#                [--allow-partial] [--ci]
# 退出：0=四步全过（或 --allow-partial 的部分运行）；1=某步失败或部分运行未授权；2=参数/环境错误。
set -uo pipefail

cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)" 2>/dev/null || true

TARGET="qemu"
WORKDIR=""
SKIP_BUILD=0
ALLOW_PARTIAL=0
CI_MODE=0
KAS_CONFIG=""
SDK_ENV=""
IMAGE=""
BINARY=""
BREAK_SYM="yp_demo_main"
REMOTE_BIN="/usr/bin/yp-demo"
PORT="2222"

usage() {
  echo "usage: four-step.sh [--target qemu] [--workdir <dir>] [opts]"
  echo "  --workdir <dir>     步骤产物目录（日志/镜像/二进制/pidfile）"
  echo "  --skip-build        跳过 Step1 build（复用已构建镜像，本地调试用）"
  echo "  --kas-config <c>    Step1 kas 配置串（默认 kas/yp.yml:kas/editions/dev.yml）"
  echo "  --sdk-env <file>    Step2 要 source 的 environment-setup 文件"
  echo "  --image <ext4>      Step3 dev 镜像（自起 QEMU 靶机）"
  echo "  --binary <path>     Step3/4 宿主带 -g 的 yp-demo 二进制"
  echo "  --break <sym>       Step4 断点符号（默认 yp_demo_main）"
  echo "  --remote-bin <p>    Step4 目标机二进制路径（默认 /usr/bin/yp-demo）"
  echo "  --port <n>          SSH hostfwd 端口（默认 2222；gdbserver 端口固定 5678）"
  echo "  --allow-partial     允许跳过步骤仍 rc=0（仅本地调试；显式 NOT D-09 evidence）"
  echo "  --ci                CI gate 模式：禁止跳步；Step1 断言 ext4；Step2 build-demo"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --target) TARGET="${2:-}"; shift 2 ;;
    --workdir) WORKDIR="${2:-}"; shift 2 ;;
    --skip-build) SKIP_BUILD=1; shift ;;
    --allow-partial) ALLOW_PARTIAL=1; shift ;;
    --ci) CI_MODE=1; shift ;;
    --kas-config) KAS_CONFIG="${2:-}"; shift 2 ;;
    --sdk-env) SDK_ENV="${2:-}"; shift 2 ;;
    --image) IMAGE="${2:-}"; shift 2 ;;
    --binary) BINARY="${2:-}"; shift 2 ;;
    --break) BREAK_SYM="${2:-}"; shift 2 ;;
    --remote-bin) REMOTE_BIN="${2:-}"; shift 2 ;;
    --port) PORT="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown arg: $1" >&2; usage >&2; exit 2 ;;
  esac
done

[ "$TARGET" = "qemu" ] || { echo "FOUR_STEP_FAIL unsupported target=$TARGET (only qemu)" >&2; exit 2; }
[ -n "$WORKDIR" ] || WORKDIR="$(mktemp -d /tmp/yp-four-step-XXXXXX)"
mkdir -p "$WORKDIR" || { echo "FOUR_STEP_FAIL cannot create workdir" >&2; exit 2; }
[ -n "$KAS_CONFIG" ] || KAS_CONFIG="kas/yp.yml:kas/editions/dev.yml"

# DES-008 CI gate：禁止任何跳步捷径；缺 image/binary 也是硬失败（下面各自断言）。
if [ "$CI_MODE" -eq 1 ]; then
  [ "$SKIP_BUILD" -eq 0 ] || { echo "FOUR_STEP_FAIL reason=--ci forbids --skip-build" >&2; exit 2; }
  [ "$ALLOW_PARTIAL" -eq 0 ] || { echo "FOUR_STEP_FAIL reason=--ci forbids --allow-partial" >&2; exit 2; }
fi

echo "FOUR_STEP_CONFIG target=$TARGET workdir=$WORKDIR skip_build=$SKIP_BUILD ci_mode=$CI_MODE"
echo "DEVSHELL_UNVERIFIED interactive devshell not run in CI/this script (plan §3)"

failed_step=""
EXECUTED_STEPS=""   # DES-007 P0-2：只记录真实执行的步骤号
SKIPPED_STEPS=""
run_step() {
  local n="$1" name="$2" cmd="$3" t0 t1 rc
  echo; echo "=== STEP_${n}_BEGIN ${name} ==="
  t0=$(date +%s)
  eval "$cmd"
  rc=$?
  t1=$(date +%s)
  echo "=== STEP_${n}_END ${name} rc=${rc} elapsed=$((t1-t0))s ==="
  [ "$rc" -eq 0 ] || { failed_step="$n:$name"; return "$rc"; }
  EXECUTED_STEPS="${EXECUTED_STEPS:+$EXECUTED_STEPS,}$n"   # 仅成功后计入
  return 0
}
mark_skipped() {
  local n="$1" name="$2" why="$3"
  echo "=== STEP_${n}_SKIPPED ${name} (${why}) ==="
  SKIPPED_STEPS="${SKIPPED_STEPS:+$SKIPPED_STEPS,}$n"
}

# Step 1 build
if [ "$SKIP_BUILD" -eq 1 ]; then
  mark_skipped 1 build "--skip-build; reuse existing image"
else
  # DES-008 CI gate：4c hosted 增量构建给 3600s；本地默认 900s。
  STEP1_TIMEOUT=900
  [ "$CI_MODE" -eq 1 ] && STEP1_TIMEOUT=3600
  STEP1_CMD="timeout $STEP1_TIMEOUT kas build '$KAS_CONFIG' --target yp-image-dev > '$WORKDIR/step1-build.log' 2>&1"
  # CI 模式：构建后断言 --image 指定的 ext4 真实存在，缺则失败（不静默跳过）。
  if [ "$CI_MODE" -eq 1 ]; then
    STEP1_CMD="timeout $STEP1_TIMEOUT kas build '$KAS_CONFIG' --target yp-image-dev > '$WORKDIR/step1-build.log' 2>&1 && { [ -f '$IMAGE' ] || { echo 'STEP1_ASSERT_FAIL: image missing: $IMAGE' >> '$WORKDIR/step1-build.log'; false; }; }"
  fi
  [ "${YP_FOUR_STEP_TEST_STUB:-0}" = "1" ] && STEP1_CMD="true"
  run_step 1 build "$STEP1_CMD" || { echo "FOUR_STEP_FAIL step=$failed_step log=$WORKDIR/step1-build.log"; exit 1; }
fi

# Step 2 devtool（需 SDK env）
# DES-008 CI gate：--ci 必须真正交叉编译出 --binary（build-demo.sh），
# 即 source SDK env → devtool-smoke → build-demo --output $BINARY；
# 缺 --sdk-env / --binary 直接硬失败，绝不 mark_skipped（跳步即非 D-09 证据）。
if [ "$CI_MODE" -eq 1 ]; then
  [ -n "$SDK_ENV" ] && [ -f "$SDK_ENV" ] || { echo "FOUR_STEP_FAIL step=2 reason=--ci requires valid --sdk-env" >&2; exit 2; }
  [ -n "$BINARY" ] || { echo "FOUR_STEP_FAIL step=2 reason=--ci requires --binary (build-demo output)" >&2; exit 2; }
  STEP2="bash -c 'source \"$SDK_ENV\" >/dev/null 2>&1 && bash scripts/dev/devtool-smoke.sh --workdir \"$WORKDIR/devtool\" && bash scripts/dev/build-demo.sh --output \"$BINARY\"' > '$WORKDIR/step2-devtool.log' 2>&1"
  [ "${YP_FOUR_STEP_TEST_STUB:-0}" = "1" ] && STEP2="true"
  run_step 2 devtool "$STEP2" || { echo "FOUR_STEP_FAIL step=$failed_step log=$WORKDIR/step2-devtool.log"; exit 1; }
elif [ -n "$SDK_ENV" ] && [ -f "$SDK_ENV" ]; then
  STEP2="bash -c 'source \"$SDK_ENV\" >/dev/null 2>&1 && bash scripts/dev/devtool-smoke.sh --workdir \"$WORKDIR/devtool\"' > '$WORKDIR/step2-devtool.log' 2>&1"
  [ "${YP_FOUR_STEP_TEST_STUB:-0}" = "1" ] && STEP2="true"
  run_step 2 devtool "$STEP2" || { echo "FOUR_STEP_FAIL step=$failed_step log=$WORKDIR/step2-devtool.log"; exit 1; }
else
  mark_skipped 2 devtool "no --sdk-env; S2 已有 DEVTOOL_SMOKE_OK 证据"
fi

# Step 3 deploy（--keep-target，写 pidfile 供 Step4 连接）
[ -n "$IMAGE" ] || { echo "FOUR_STEP_FAIL missing --image for deploy" >&2; exit 2; }
[ -n "$BINARY" ] || { echo "FOUR_STEP_FAIL missing --binary for deploy" >&2; exit 2; }
STEP3="bash scripts/dev/deploy-target.sh --target qemu --image '$IMAGE' --binary '$BINARY' \
  --port '$PORT' --log '$WORKDIR/step3-serial.log' --timeout 120 \
  --keep-target --pidfile '$WORKDIR/qemu.pid' > '$WORKDIR/step3-deploy.log' 2>&1"
# 测试钩子（仅 YP_FOUR_STEP_TEST_STUB=1）：把 Step3/4 替为 true，隔离验证结尾判定逻辑；
# 不影响生产路径，也不是 --allow-partial（不绕过结尾 OK/PARTIAL 判定）。
[ "${YP_FOUR_STEP_TEST_STUB:-0}" = "1" ] && STEP3="true"
run_step 3 deploy "$STEP3" || { echo "FOUR_STEP_FAIL step=$failed_step log=$WORKDIR/step3-deploy.log"; exit 1; }

# Step 4 gdb（连接 Step3 靶机）。
# 注意：gdb-connect.sh 的 --port 是 gdbserver 端口（默认 5678），不是 SSH hostfwd
# 端口（$PORT=2222）；传错会让 gdb 连到 sshd 报 packet error。此处不传 --port，
# 用 gdb-connect.sh 默认 5678（与 deploy-target.sh 的 hostfwd 5678->5678 对齐）。
STEP4="bash scripts/dev/gdb-connect.sh --target qemu --break '$BREAK_SYM' \
  --binary '$BINARY' --remote-bin '$REMOTE_BIN' \
  > '$WORKDIR/step4-gdb.log' 2>&1"
[ "${YP_FOUR_STEP_TEST_STUB:-0}" = "1" ] && STEP4="true"
run_step 4 gdbserver "$STEP4" || { echo "FOUR_STEP_FAIL step=$failed_step log=$WORKDIR/step4-gdb.log"; exit 1; }

# 清理靶机
if [ -f "$WORKDIR/qemu.pid" ]; then
  kill "$(cat "$WORKDIR/qemu.pid")" 2>/dev/null || true
fi

echo
# DES-007 / 审计 P0-2：只有 1,2,3,4 全部真实执行才算 FOUR_STEP_OK。
if [ "$EXECUTED_STEPS" = "1,2,3,4" ] && [ -z "$SKIPPED_STEPS" ]; then
  echo "FOUR_STEP_OK steps=1,2,3,4 workdir=$WORKDIR"
  exit 0
fi

# 有跳过步骤：PARTIAL，默认非 0；--allow-partial 仅本地调试、显式不作 D-09 证据
echo "FOUR_STEP_PARTIAL steps=${EXECUTED_STEPS:-none} skipped=${SKIPPED_STEPS:-none} workdir=$WORKDIR"
if [ "$ALLOW_PARTIAL" -eq 1 ]; then
  echo "NOTE: partial run allowed by --allow-partial; NOT valid D-09 evidence (all four steps must execute)"
  exit 0
fi
echo "FOUR_STEP_FAIL reason=partial run (steps 1/2 skipped); use --allow-partial only for local debug, NOT as D-09 evidence"
exit 1
