# YP-M1-AUDIT-001 · M1.0 完成情况审计

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-AUDIT-001 |
| 版本 | v1.0 |
| 审计对象 | `m1.0` = `7f771a1`；分支 `feat-m1-dev-platform` 当前 `95d996c` |
| 审计日期 | 2026-11-28 |
| 审计人 | zeek.zhao |
| 结论 | 工程实现大部分完成；**M1.0 的 D-09 验收不成立**，D-01/D-02/D-08 存在口径缺口。`m1.0` tag 不应移动，需开 `m1.1` 修正验收与 CI |

## 1. 先说结论

M1 不是“没做”，而是“做了大量真实工作，但最后把部分本地证据/框架绿色写成了完整验收通过”。

- **真实通过**：S0 QEMU 启动、S1 dev/prod 镜像与包组、S3 deploy/gdbserver、S4 本地 buildhistory/check-layer 核心用例、D-05 的 gdbserver/源码行/debuginfod 证据。
- **未真实通过**：D-09“四步流程 CI 连续 3 次 green”。
- **口径不完整**：D-01（`recipetool`/`devshell`/`python devshell`/宿主 `quilt` 未取证）、D-02（`devtool ide-sdk` 实际不可用却写通过）、D-08（`test_world` 未跑却写通过）。
- **已发布 tag**：`m1.0` = `7f771a1`，`release-m1` = `7f771a1`；tag 不能移动，修正走 `m1.1`。

## 2. P0 · D-09 CI 不是四步流程

### 事实

`.github/workflows/m1-dev.yml` 的 `build-dev` 明确只执行：

```text
STEP_1 build: FRAMEWORK_ONLY (no warm sstate image -> no cold build on hosted runner)
LOCAL_EVIDENCE_SEPARATE: dev build BUILD_RC=0 recorded in docs/m1/reviews/RV-M1-S1.md
```

`four-step` 明确只执行：

```text
STEP_2 devtool  : local evidence DEVTOOL_SMOKE_OK (S2)
STEP_3 deploy   : local evidence DEPLOY_OK+YP_DEMO_MARKER (S3)
STEP_4 gdbserver: local evidence GDB_BREAKPOINT_HIT+SOURCE_LINE_OK (S3)
bash -n scripts/dev/four-step.sh scripts/dev/deploy-target.sh scripts/dev/gdb-connect.sh
```

它没有执行 `four-step.sh`，没有 bitbake，没有 deploy，没有 gdbserver。三次 green 只能证明 gate、资源打印、echo 与语法检查通过，不能证明“四步流程在 CI 中稳定通过”。

`acceptance.md` §4 自己也写了“`build-dev`/`four-step` 为框架 + 本地证据引用”，但 §1 仍把 D-09 判为“通过”。这是验收结论与证据之间的矛盾。

### 影响

- D-09 是 M1 的出口句；D-09 不成立，`m1.0` 的“D 组 P1 全通过”不成立。
- `m1.0` tag message 写“four-step CI 3/3 green”，属于过度表述；tag 已推送，不应改写，需在 `m1.1` 记录更正。
- 3/3 green 的 run id 真实存在，但绿的是框架 job，不是四步 E2E。

### 修正

1. `acceptance.md` 的 D-09 改为 `未通过` 或 `部分通过（仅 CI 框架）`，直到 CI 真正执行四步。
2. `m1-dev.yml` 要么真正执行 `four-step.sh`（允许分 job、缓存、artifact），要么明确改名为“M1 CI framework”，不得再用 `four-step` 命名。
3. `m1.1` 重新做 D-09 3/3；不得用本地 `FOUR_STEP_OK` 替代 CI。
4. `m1.0` tag 不动；`m1.1` 的 acceptance 写明“m1.0 的 D-09 为过度结论，本版更正”。

## 3. P0 · `four-step.sh` 跳过步骤仍报四步全过

### 事实

`scripts/dev/four-step.sh`：

- `--skip-build` 时打印 `STEP_1_SKIPPED`，但最终仍输出：
  `FOUR_STEP_OK steps=1,2,3,4`；
- 没有 `--sdk-env` 时打印 `STEP_2_SKIPPED`，最终仍输出 `steps=1,2,3,4`；
- S4 的本地证据正是“`--skip-build` + 无 `--sdk-env`”，所以 `FOUR_STEP_OK steps=1,2,3,4` 不是完整四步。

### 影响

- 本地 D-09 证据被夸大；即使未来 CI 调用该脚本，也可能在 Step1/2 跳过时误报全过。
- 负向路径没有覆盖“Step1/2 跳过但整体仍 0”的场景。

### 修正

- 运行计数 `executed_steps`，只有 1/2/3/4 都真实执行才输出 `FOUR_STEP_OK steps=1,2,3,4`；否则输出 `FOUR_STEP_PARTIAL steps=<实际>` 并非 0（或至少不得作为 D-09 证据）。
- `--skip-build`/无 SDK 只用于本地调试，必须显式禁止在 M1 gate 使用；可在脚本中加 `--allow-partial` 才允许跳过。
- 增加负向测试：`--skip-build` 时必须 `FOUR_STEP_PARTIAL`/非 0，不能 `FOUR_STEP_OK`。

## 4. P1 · D-01 覆盖不完整

PRD D-01 列了 `devtool`、`recipetool`、`devshell`、`python devshell`、`quilt`、`gdbserver`、`perf`、`strace`、`trace-cmd`。

已取证：

- 宿主 `devtool add/modify/build`（`DEVTOOL_SMOKE_OK`）；
- 目标镜像 `gdbserver`/`perf`/`strace`/`trace-cmd`（`which` 命中）；
- target `quilt` 在包组中（但未单独执行）。

未取证：

- `recipetool` 未执行；
- `devshell` / `python devshell` 交互式，标 `UNVERIFIED`；
- 宿主 `quilt` 未执行（target 版不等于宿主版）。

结论：D-01 只能是“部分通过”。要么补 `recipetool`、宿主 `quilt`、`devshell`（伪终端/批处理）证据，要么在 `m1.1` 明确降级。

## 5. P1 · D-02 `devtool ide-sdk` 实际不可用

`RV-M1-S2` 明确记录：

```text
devtool ide-sdk --help -> IDE_SDK_UNAVAILABLE（本 pin 该子命令 --help 退出非 0；非阻断）
```

PRD D-02 写“`devtool ide-sdk` 可用”。当前证据只能证明 `devtool add/modify/build` 可用，不能证明 `ide-sdk` 可用。

结论：D-02 只能是“部分通过”；要么补 `ide-sdk` 可用的证据，要么在 `m1.1` 登记偏离并改判。

## 6. P1 · D-08 `test_world` 未跑

`RV-M1-S4` 记录：正向 `test_readme`/`test_security`/`test_signatures` 等核心用例 ok，但 `test_world` 在 8G 沙箱卡住，标 `PARTIAL`。

`acceptance.md` 仍把 D-08 判为“通过”。若 PRD 的“yocto-check-layer”要求完整套件，应判 `部分通过`；若项目接受“核心用例 + 负向坏层”为 D-08 判据，则必须在 acceptance 里明确“test_world 不纳入 M1 判据”，不能只藏在 RV 里。

## 7. 已发布状态与不可变项

- `m1.0` = `7f771a1`；annotated tag 对象 `97a0cff`；`release-m1` = `7f771a1`。
- `feat-m1-dev-platform` 当前 `95d996c`，是 tag 后的 CI 记录提交；`m1.0` 不包含该提交。
- `m0.1.3` 及之前 tag 未移动；本轮审计不改任何 tag。
- 因为 `m1.0` 已推送，不能移动/强推；所有修正进入 `m1.1`，`release-m1` 只允许快进。

## 8. 建议的 M1.1 顺序

1. 先改 `acceptance.md`：D-09 `未通过`，D-01/D-02/D-08 `部分通过`，并写明 `m1.0` 的过度结论。
2. 修 `four-step.sh` 的跳过计数与 `FOUR_STEP_OK` 条件。
3. 让 CI 真正执行四步：可拆 job、用 GHCR/artifact 缓存；若 hosted 无法跑，D-09 保持未通过，不造假。
4. 补 D-01（`recipetool`、宿主 `quilt`、`devshell`）/D-02（`ide-sdk`）/D-08（`test_world` 或明确排除）证据。
5. 全部满足后打 `m1.1`，`release-m1` 快进；M2 从 `m1.1` 拉，不从 `m1.0` 拉。

## 9. 审计未改动

本次未改代码、未改 acceptance、未移动 tag；只新增本审计记录并推送分支。以上为现状判断与建议。
