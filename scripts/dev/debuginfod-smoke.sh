#!/usr/bin/env bash
# M1-S3E（DES-006）：D-05-c debuginfod/minidebuginfo 闭环实测。
# 容器内建最小 feed（带 -g + build-id 的 yp-demo -> stripped/debuginfo/minidebug 三态），
# 起本地 debuginfod -F 服务按 build-id 索引；宿主 gdb 三段批处理断言：
#   1) stripped 无 debuginfod      -> 无符号（负向对照 DBG_NOSYM_NEG）
#   2) stripped + .gnu_debugdata   -> 符号恢复（MINIDEBUGINFO_OK）
#   3) stripped + debuginfod URL   -> info line/list 源码行（DEBUGINFOD_LINE_OK）
# 另用 debuginfod-find 按 build-id 命中（DEBUGINFOD_FIND_OK）。
# 不全局重建 dev 镜像、不引入 remote debuginfod（plan §7 本地最小服务口径）。
set -uo pipefail

CONTAINER="yp-m1-build"
WORKDIR="/work/d05c"
PORT="8002"
GDB="$(command -v gdb 2>/dev/null || true)"
LOG=""
KEEP=0
HOST_TMP=""

usage() {
  echo "usage: debuginfod-smoke.sh [opts]"
  echo "  --container <name>  构建容器名（默认 yp-m1-build）"
  echo "  --workdir   <path>  容器内工作目录（默认 /work/d05c）"
  echo "  --port      <p>     debuginfod 宿主可达端口（默认 8002）"
  echo "  --gdb       <path>  宿主 gdb（默认 PATH gdb）"
  echo "  --log       <path>  原始输出落盘"
  echo "  --keep             保留 debuginfod 服务供复查（默认退出时 kill）"
  echo "  -h|--help"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --container) CONTAINER="${2:-}"; shift 2 ;;
    --workdir)   WORKDIR="${2:-}"; shift 2 ;;
    --port)      PORT="${2:-}"; shift 2 ;;
    --gdb)       GDB="${2:-}"; shift 2 ;;
    --log)       LOG="${2:-}"; shift 2 ;;
    --keep)      KEEP=1; shift ;;
    -h|--help)   usage; exit 0 ;;
    *) echo "未知参数: $1" >&2; usage >&2; exit 2 ;;
  esac
done

fail() { echo "D05C_FAIL reason=$*"; cleanup; exit 1; }
step() { echo; echo "=== $* ==="; }

dexec() { docker exec "$CONTAINER" bash -lc "$1"; }

cleanup() {
  [ -n "$HOST_TMP" ] && [ -d "$HOST_TMP" ] && rm -rf "$HOST_TMP"
  if [ "$KEEP" -eq 0 ] && [ -n "${DID_PID:-}" ]; then
    dexec "kill $DID_PID 2>/dev/null || true" >/dev/null 2>&1 || true
    echo "debuginfod stopped (pid=$DID_PID)"
  fi
}
trap cleanup EXIT

# ---- 前置检查 ----
docker inspect "$CONTAINER" >/dev/null 2>&1 || fail "container not found: $CONTAINER"
docker inspect "$CONTAINER" --format '{{.State.Running}}' 2>/dev/null | grep -q true || fail "container not running: $CONTAINER"
[ -n "$GDB" ] && [ -x "$GDB" ] || fail "gdb not found (use --gdb)"
echo "GDB=$GDB ($($GDB --version 2>/dev/null | head -1))"

HOST_TMP="$(mktemp -d /tmp/d05c-host.XXXXXX)" || fail "mktemp failed"

# ---- 容器内：编译 yp-demo，造三态二进制 + 最小 feed ----
step "container: build yp-demo (-g, build-id) and 3 variants"
cat > /tmp/d05c-yp-demo.c.$$ <<'EOF'
#include <stdio.h>
int yp_demo_main(void) {
    printf("YP_DEMO_MARKER\n");
    return 0;
}
int main(void) { return yp_demo_main(); }
EOF
docker cp /tmp/d05c-yp-demo.c.$$ "$CONTAINER:$WORKDIR/yp-demo.c" >/dev/null 2>&1 \
  || { dexec "mkdir -p $WORKDIR/feed $WORKDIR/db" >/dev/null 2>&1; docker cp /tmp/d05c-yp-demo.c.$$ "$CONTAINER:$WORKDIR/yp-demo.c" >/dev/null 2>&1; } \
  || fail "cannot copy source into container"
rm -f /tmp/d05c-yp-demo.c.$$

BUILD_SCRIPT="
set -e
mkdir -p $WORKDIR/feed $WORKDIR/db
cd $WORKDIR
gcc -g -O0 -Wl,--build-id=sha1 -o yp-demo yp-demo.c
BID=\$(readelf -n yp-demo | awk '/Build ID:/{print \$3; exit}')
echo \"BUILD_ID=\$BID\"
[ -n \"\$BID\" ] || { echo 'NO_BUILD_ID'; exit 1; }
objcopy --only-keep-debug yp-demo feed/yp-demo.debug
strip --strip-all -o yp-demo-stripped yp-demo
# minidebuginfo: 去掉 DWARF 段，保留符号表，xz 压缩后注入 .gnu_debugdata
cp feed/yp-demo.debug minidebug.tmp
objcopy --remove-section=.debug_info --remove-section=.debug_abbrev \
  --remove-section=.debug_line --remove-section=.debug_str \
  --remove-section=.debug_line_str --remove-section=.debug_ranges \
  --remove-section=.debug_macro minidebug.tmp 2>/dev/null || true
xz -c minidebug.tmp > minidebug.xz
objcopy --add-section .gnu_debugdata=minidebug.xz \
  --set-section-flags .gnu_debugdata=readonly,data yp-demo-stripped yp-demo-minidebug
echo '--- readelf -S: stripped (no debug) ---'
readelf -S yp-demo-stripped | grep -c debug_info || echo 0
echo '--- readelf -S: minidebug (.gnu_debugdata) ---'
readelf -S yp-demo-minidebug | grep gnu_debugdata
"
dexec "$BUILD_SCRIPT" | tee "$HOST_TMP/build.out" || fail "container build failed"
BID="$(grep -E '^BUILD_ID=' "$HOST_TMP/build.out" | tail -1 | cut -d= -f2)"
[ -n "$BID" ] || fail "no build id"
echo "BUILD_ID=$BID"

# ---- 容器内：起 debuginfod -F 服务 ----
step "container: start local debuginfod -F on port $PORT"
LIBS="$(dexec "SC=/work/s2build/build/tmp/sysroots-components/x86_64; for d in \$SC/*/usr/lib; do [ -d \"\$d\" ] && printf '%s:' \"\$d\"; done")"
[ -n "$LIBS" ] || fail "no native lib path"
DBIN="/work/s2build/build/tmp/sysroots-components/x86_64/elfutils-native/usr/bin/debuginfod"
FIND="/work/s2build/build/tmp/sysroots-components/x86_64/elfutils-native/usr/bin/debuginfod-find"
dexec "test -x $DBIN" >/dev/null 2>&1 || fail "debuginfod binary not found: $DBIN"
# 端口占用清理
dexec "pkill -f 'debuginfod .* -p $PORT ' 2>/dev/null || true" >/dev/null 2>&1 || true
dexec "LD_LIBRARY_PATH='$LIBS' setsid $DBIN -F -d $WORKDIR/db/did.sqlite -p $PORT $WORKDIR/feed > $WORKDIR/debuginfod.log 2>&1 < /dev/null & echo \$!" > "$HOST_TMP/pid" 2>&1
DID_PID="$(tr -dc '0-9' < "$HOST_TMP/pid")"
[ -n "$DID_PID" ] || fail "cannot start debuginfod"
echo "DEBUGINFOD_PID=$DID_PID"
sleep 4
dexec "kill -0 $DID_PID 2>/dev/null" >/dev/null 2>&1 || { dexec "tail -20 $WORKDIR/debuginfod.log"; fail "debuginfod died"; }

# 容器 IP（bridge）
CIP="$(docker inspect "$CONTAINER" --format '{{.NetworkSettings.IPAddress}}' 2>/dev/null)"
[ -n "$CIP" ] || fail "no container IP"
URL="http://${CIP}:${PORT}"
echo "DEBUGINFOD_URL=$URL"

# ---- debuginfod-find 按 build-id 命中（全新缓存）----
step "debuginfod-find debuginfo by build-id (fresh cache)"
dexec "rm -rf $WORKDIR/gdbcache-host && mkdir -p $WORKDIR/gdbcache-host"
FIND_OUT="$(dexec "LD_LIBRARY_PATH='$LIBS' DEBUGINFOD_CACHE_PATH=$WORKDIR/gdbcache-host DEBUGINFOD_URLS='$URL' $FIND debuginfo $BID 2>&1")"
FRc=$?
echo "$FIND_OUT"
[ "$FRc" -eq 0 ] && echo "DEBUGINFOD_FIND_OK buildid=$BID" || fail "debuginfod-find failed (rc=$FRc)"
dexec "grep -q 'GET /buildid/$BID/debuginfo 200' $WORKDIR/debuginfod.log" >/dev/null 2>&1 \
  && echo "DEBUGINFOD_HTTP_OK GET /buildid/$BID/debuginfo 200" \
  || { dexec "tail -25 $WORKDIR/debuginfod.log"; fail "no HTTP 200 build-id hit in server log"; }

# ---- docker cp 二进制到宿主 ----
step "copy stripped/minidebug binaries to host"
docker cp "$CONTAINER:$WORKDIR/yp-demo-stripped" "$HOST_TMP/yp-demo-stripped" >/dev/null 2>&1 || fail "cp stripped failed"
docker cp "$CONTAINER:$WORKDIR/yp-demo-minidebug" "$HOST_TMP/yp-demo-minidebug" >/dev/null 2>&1 || fail "cp minidebug failed"
docker cp "$CONTAINER:$WORKDIR/yp-demo.c" "$HOST_TMP/yp-demo.c" >/dev/null 2>&1 || fail "cp source failed"
chmod +x "$HOST_TMP/yp-demo-stripped" "$HOST_TMP/yp-demo-minidebug"

# ---- gdb 三段批处理 ----
ALL_LOG="$(mktemp /tmp/d05c-gdb-all.XXXXXX)" || fail "mktemp failed"

run_gdb() {
  local label="$1"; shift
  echo; echo "=== gdb: $label ==="
  "$GDB" -batch "$@" 2>&1 | tee -a "$ALL_LOG"
  return "${PIPESTATUS[0]}"
}

# 段1：负向对照（stripped 无 debuginfod，应无符号）
step "seg1: stripped WITHOUT debuginfod (expect NO symbol)"
run_gdb seg1 \
  -ex "set debuginfod enabled off" \
  -ex "file $HOST_TMP/yp-demo-stripped" \
  -ex "info functions yp_demo_main" \
  -ex "info line yp_demo_main" >/dev/null 2>&1
if grep -q 'Function "yp_demo_main" not defined' "$ALL_LOG"; then
  echo "DBG_NOSYM_NEG stripped binary has no symbol (expected)"
else
  fail "seg1 negative control failed: stripped binary unexpectedly has symbol"
fi

# 段2：minidebuginfo 恢复符号（无 debuginfod）
step "seg2: stripped + .gnu_debugdata (expect symbol via minidebuginfo)"
"$GDB" -batch \
  -ex "set debuginfod enabled off" \
  -ex "file $HOST_TMP/yp-demo-minidebug" \
  -ex "info functions yp_demo_main" \
  -ex "info address yp_demo_main" 2>&1 | tee -a "$ALL_LOG" >/dev/null
if grep -qE 'yp_demo_main' "$ALL_LOG" && grep -qE 'Non-debugging symbols|is at 0x' "$ALL_LOG"; then
  echo "MINIDEBUGINFO_OK symbol=yp_demo_main via .gnu_debugdata"
else
  fail "seg2 minidebuginfo symbol not restored"
fi

# 段3：debuginfod 提供源码行（核心）
step "seg3: stripped + debuginfod URL (expect source line via external debuginfo)"
rm -rf "$HOST_TMP/gdb-debuginfod-cache"; mkdir -p "$HOST_TMP/gdb-debuginfod-cache"
DEBUGINFOD_CACHE_PATH="$HOST_TMP/gdb-debuginfod-cache" \
DEBUGINFOD_URLS="$URL" \
"$GDB" -batch \
  -ex "set debuginfod enabled on" \
  -ex "set substitute-path $WORKDIR $HOST_TMP" \
  -ex "file $HOST_TMP/yp-demo-stripped" \
  -ex "info line yp_demo_main" \
  -ex "list yp_demo_main" 2>&1 | tee -a "$ALL_LOG" >/dev/null
if grep -q 'Downloading separate debug info' "$ALL_LOG" \
   && grep -qE 'Line [0-9]+ of ".*yp-demo\.c"' "$ALL_LOG" \
   && grep -qE 'yp_demo_main\(void\)|printf\("YP_DEMO_MARKER' "$ALL_LOG"; then
  LINE_INFO="$(grep -E 'Line [0-9]+ of ".*yp-demo\.c"' "$ALL_LOG" | tail -1)"
  echo "DEBUGINFOD_LINE_OK $LINE_INFO"
else
  tail -30 "$ALL_LOG"
  fail "seg3 debuginfod source line not resolved"
fi

# ---- 汇总 ----
step "summary"
echo "debuginfod + minidebuginfo evidence:"
echo "  BUILD_ID=$BID"
echo "  DBG_NOSYM_NEG          PASS (stripped has no symbol)"
echo "  MINIDEBUGINFO_OK       PASS (symbol via .gnu_debugdata)"
echo "  DEBUGINFOD_FIND_OK     PASS (build-id hit)"
echo "  DEBUGINFOD_HTTP_OK     PASS (GET /buildid/$BID/debuginfo 200)"
echo "  DEBUGINFOD_LINE_OK     PASS (source line via external debuginfo)"
echo "D05C_OK debuginfod + minidebuginfo closed (D-05-c PASSED)"

# 落盘原始证据
if [ -n "$LOG" ]; then
  {
    echo "=== build (container) ==="; cat "$HOST_TMP/build.out"
    echo "=== debuginfod-find ==="; echo "$FIND_OUT"
    echo "=== gdb three segments ==="; cat "$ALL_LOG"
    echo "=== server log tail ==="; dexec "tail -30 $WORKDIR/debuginfod.log" 2>/dev/null
  } > "$LOG"
  echo "D05C_LOG=$LOG"
fi
rm -f "$ALL_LOG"
echo "D05C_DONE"
