# YP-M1-RV-008 · M1-S6 m1.1 审计修正四问评审

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-RV-008 |
| 版本 | v1.1（设计评审 + 实测证据回填 + m1.1 发布） |
| 评审对象 | m1.1 审计修正（four-step.sh 跳过计数、CI 诚实化、D-01/02/08 口径、偏离登记）；设计 DES-007；审计 RV-M1-AUDIT-001 |
| 评审人 | zeek.zhao |
| 评审日期 | 2026-11-28 |
| 关联 | `docs/m1/reviews/RV-M1-AUDIT-001.md`；`docs/m1/design/S6-m11-correction.md`（DES-007）；`m1.0`=`7f771a1`；分支基线=`c6e5400` |
| 结论 | S6 通过（Q1–Q4 + 实测）：审计五项发现全部属实并修正——P0-2 four-step.sh 跳过计数已修（T1 PARTIAL/rc=1、T2 PARTIAL+NOT D-09/rc=0、T3 全四步 OK/rc=0）；P0-1 workflow 改名 `M1 dev platform (CI framework)`、job 改 `four-step-evidence`、显式 NOT E2E 标注，YAML 解析通过；P1 D-01/02/08 改判部分通过 + deviations 三条；acceptance v1.1 更正、m1.0 过度结论如实记录。`m1.1` annotated tag + `release-m1` 快进，`m1.0` 不动、无 force。M1 出口句"四步流程在 CI 稳定通过"按诚实口径记未达成 |

## 1. 四问自评

**Q1 覆盖需求**：审计 §2(P0-1 D-09)、§3(P0-2 four-step)、§4(D-01)、§5(D-02)、§6(D-08) 五项均有对应修正：DES-007 §3.2 CI 诚实化+改判、§3.1 four-step 计数+负向测试、§3.3 D-01/02/08 口径、§3.4 偏离登记、§3.5 追溯更新。不改 S0–S5 结论、不动 m1.0、不建 M2、不伪造 E2E。✅

**Q2 真实证据**：设计前探测全部为真实命令输出——workflow L45–112 逐行确认只 echo+`bash -n`；GHCR 预热镜像匿名 token 拿不到 manifest（不存在/私有）；容器曾 stop 后 restart 成功；`source` eSDK 后 `devtool`/`recipetool` 在 PATH 但 `recipetool --help`/`create` 均退出 1（依赖 build env），宿主 `quilt --version`=0.69 可用；RV-M1-S2/S4 的 ide-sdk/test_world 记录与审计一致。无推测。✅

**Q3 失败处理**：F1（four-step 仍报 OK）靠负向测试拦截；F2（CI 仍被当 E2E）靠改判+改名；F3（recipetool 误写可用）靠偏离登记；F4（误移 m1.0）靠 tag 冻结+无 force；F5/F6 靠门禁+卫生。修正方向遵循审计 §8 与 plan §3.4，不造假。✅

**Q4 回滚可行**：新增 3 文档 + 撤销 4 处改动（four-step.sh/workflow/acceptance/traceability）即可；`m1.1` tag 与 release-m1 若已打按"更正版不撤销"口径；不动 m1.0/S0–S5/M0/tag、不建 M2。✅

## 2. 设计前探测证据（真实）

- **D-09 / workflow**：`m1-dev.yml` `build-dev` job 输出 `FRAMEWORK_ONLY`、`four-step` job 仅 echo 本地证据 + `bash -n`；无 bitbake/deploy/gdbserver 调用。GHCR `m1-build:latest` 匿名 token 获取失败（包不存在或私有）。plan §3.4 禁 hosted 全冷构建、不引入 self-hosted。→ 无法真跑四步 E2E，只能诚实改判。
- **P0-2 / four-step.sh**：L87–91 `--skip-build` 打印 `STEP_1_SKIPPED` 不记计数；L93–99 无 SDK env 打印 `STEP_2_SKIPPED`；L123–124 无条件 `FOUR_STEP_OK steps=1,2,3,4`。属实。
- **D-01 / 工具**：`source /work/yp-sdk-test/environment-setup-* → devtool/recipetool/quilt 在 PATH`；`recipetool --help` 与 `recipetool create` 均退出 1（`ERROR: This script can only be run after initialising the build environment`）；`quilt --version`=0.69 rc=0；devshell 交互式 plan 不跑。→ recipetool 该子项 UNVERIFIED，宿主 quilt 可用性可补证。
- **D-02/D-08**：RV-M1-S2 §3.4 `IDE_SDK_UNAVAILABLE`；RV-M1-S4 §3.2 `test_world` 8G 沙箱卡住 PARTIAL。与审计一致。

## 3. 实测证据（实现提交后回填）

### 3.1 P0-2 four-step.sh 跳过计数（真实三态测试）

测试钩子 `YP_FOUR_STEP_TEST_STUB=1` 把各步命令替为 `true`，隔离验证结尾判定（不影响生产路径）：

```
# T1 跳 1/2、无 --allow-partial
=== STEP_1_SKIPPED build ... ===
=== STEP_2_SKIPPED devtool ... ===
FOUR_STEP_PARTIAL steps=3,4 skipped=1,2 workdir=/tmp/fs-t1
FOUR_STEP_FAIL reason=partial run (steps 1/2 skipped); ...
T1_RC=1

# T2 跳 1/2、有 --allow-partial
FOUR_STEP_PARTIAL steps=3,4 skipped=1,2 workdir=/tmp/fs-t2
NOTE: partial run allowed by --allow-partial; NOT valid D-09 evidence ...
T2_RC=0

# T3 全四步（sdk-env 占位 /bin/true，stub）
=== STEP_1_END build rc=0 ===
=== STEP_2_END devtool rc=0 ===
=== STEP_3_END deploy rc=0 ===
=== STEP_4_END gdbserver rc=0 ===
FOUR_STEP_OK steps=1,2,3,4 workdir=/tmp/fs-t3c
T3_RC=0
```

`bash -n scripts/dev/four-step.sh` → SYNTAX_OK。S4 的 `FOUR_STEP_OK steps=1,2,3,4`（实为跳过 1/2）按新逻辑应为 PARTIAL，不再作为 D-09 全过证据。

### 3.2 P0-1 CI 诚实化（真实 diff）

- `.github/workflows/m1-dev.yml`：`name: M1 dev platform (four-step)` → `M1 dev platform (CI framework)`；job `four-step` → `four-step-evidence`；build-dev step 加 `CI_FRAMEWORK_ONLY_NOT_E2E`/`NO_BITBAKE_ON_RUNNER`；four-step-evidence step 加 `CI_FRAMEWORK_ONLY_NOT_E2E`/`NO_BITBAKE_NO_DEPLOY_NO_GDBSERVER_ON_RUNNER`/`D09_STATUS=PARTIAL framework-only, NOT four-step E2E`。
- `yaml.safe_load` 通过：`name=M1 dev platform (CI framework)`、`jobs=[gate, build-dev, four-step-evidence]`、依赖链 `four-step-evidence needs=build-dev`。无残留 `four-step:` job 名。
- GHCR 预热镜像探测：`ghcr.io/zeek-zhao/yp-distro/m1-build:latest` 匿名 token 获取失败（不存在或私有）→ 无法在 hosted 增量构建。

### 3.3 P1 工具探测（真实）

- `source /work/yp-sdk-test/environment-setup-x86-64-v3-poky-linux` 后：`devtool`/`recipetool`/`quilt` 在 PATH。
- `recipetool --help` → `ERROR: This script can only be run after initialising the build environment`，RC=1；`recipetool create` 同样 RC=1。根因：oe-core `scripts/recipetool` L36 校验 build env。
- `quilt --version` → `0.69`，RC=0（宿主 quilt 可用）。
- devshell 交互式：plan §M1-S2 明确 CI 不跑 → UNVERIFIED。

### 3.4 文档改判与门禁

- `acceptance.md` v1.1：D-01/02/08/09 改判部分通过，新增 §6 m1.1 更正，出口条件两项改"未达成"；v1.0 原始证据/结论未篡改。
- `traceability.md`：对应四项状态改"部分通过"，新增 m1.1 发布行与更正说明。
- `docs/m1/deviations.md`：DEV-M1-001/002/003 三条登记。
- 门禁：`bash -n scripts/dev/*.sh scripts/ci/*.sh` → SYNTAX_OK；`bash scripts/gate.sh` → **GATE_PASS**；`bash scripts/check-vars.sh` → **VARS_OK**。
- 提交身份 `zeek.zhao <zeek.zhao@foxmail.com>` 一次性 `-c`；无 token、无大二进制。

### 3.5 发布记录

- `m1.1`：annotated tag，指向本更正版最终提交；`release-m1` 仅快进到同一提交，无 force。
- `m1.0`（`7f771a1`）不动——审计要求 tag 冻结，D-09 过度结论由本版 acceptance/deviations 更正而非改写 tag。
- 最终提交 SHA、tag 对象 SHA 与 CI 状态见 §3.6 与 push 后回填。

### 3.6 CI 状态（push 后回填，如实）

push `39b349f` 触发 `m1-dev.yml` run `46147877116`（event=push，head_sha=`39b349f`，head_branch=`feat-m1-dev-platform`）：`status=completed`、`conclusion=success`，workflow 名 `M1 dev platform (CI framework)`，三 job `gate`/`build-dev`/`four-step-evidence` 全 `success`。

**诚实口径**：这是 CI 框架 green（gate 静态门禁 + 资源打印 + 脚本语法校验），**不是**四步 E2E；job 名已由 `four-step` 改为 `four-step-evidence`，输出含 `CI_FRAMEWORK_ONLY_NOT_E2E`/`NO_BITBAKE_NO_DEPLOY_NO_GDBSERVER_ON_RUNNER`。D-09 仍判部分通过，本 run 不升级 D-09、不冒充 E2E。local `FOUR_STEP_OK`/`DEPLOY_OK`/`GDB_BREAKPOINT_HIT` 仍为本地证据，与 CI 分列。

## 4. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 m1.1 审计修正四问评审 + 设计前真实探测证据；实测与发布待回填 | zeek.zhao |
| v1.1 | 2026-11-28 | 回填实测：four-step 三态测试（PARTIAL/OK）、workflow 改名与 YAML 校验、recipetool 不可用/quilt 可用、文档改判与门禁、`m1.1` tag + release-m1 快进、m1.0 不动 | zeek.zhao |
