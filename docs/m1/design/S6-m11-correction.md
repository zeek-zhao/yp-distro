# YP-M1-DES-007 · M1-S6 m1.1 审计修正设计

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-DES-007 |
| 版本 | v1.0（设计评审；实测与回填待实现提交） |
| 状态 | 设计评审中 |
| 责任人 | zeek.zhao |
| 关联 | `docs/m1/reviews/RV-M1-AUDIT-001.md`（YP-M1-AUDIT-001 审计）；`docs/m1/plan.md` §M1-S5 §3.4 §5 §7；基线 `m1.0`=`7f771a1`、分支 `feat-m1-dev-platform`=`c6e5400` |
| 覆盖 | P0-1 D-09 过度结论、P0-2 `four-step.sh` 跳过误报、P1 D-01/D-02/D-08 口径缺口；更正 `m1.0` 验收，产出 `m1.1` |
| 硬边界 | `m1.0` tag 不动、`release-m1` 仅快进、无 `--force`；不改 M0/M0.1 结论/tag；不建 M2；不引入 self-hosted；不在 hosted 跑全冷构建（plan §3.4） |

## 1. 目的与不做的事

**目的**：落实审计 RV-M1-AUDIT-001 的发现，把 M1 验收从"部分本地证据/框架绿色写成完整通过"纠正为**证据与结论一致**的诚实状态；产出 `m1.1` 作为更正版。`m1.0` 保留为历史 tag，不动、不强推。

**不做**：
- 不伪造 CI 四步 E2E：hosted runner 无预热缓存（`ghcr.io/zeek-zhao/yp-distro/m1-build:latest` 不存在，匿名 token 拿不到 manifest）、plan §3.4 禁止 hosted 全冷构建且不引入 self-hosted → 无法在 hosted 真跑四步；D-09 按审计 §8 保持未通过/部分通过，**不写"已通过"**。
- 不把 recipetool 在 eSDK 内不可用（`--help`/`create` 均退出 1："only be run after initialising the build environment"）写成可用。
- 不把 `ide-sdk` 本 pin UNAVAILABLE 写成可用。
- 不重建镜像、不跑全冷构建（容器曾 stop、缓存仍在；本轮只做轻量 smoke 与文档修正）。

## 2. 审计发现与事实复核（设计前探测，非推测）

| 审计项 | 审计结论 | 本地复核结果 | 处理 |
|---|---|---|---|
| P0-1 D-09 | workflow 的 `build-dev`/`four-step` job 只 echo 本地证据 + `bash -n`，未跑 bitbake/deploy/gdbserver；3/3 green 只是框架绿 | `.github/workflows/m1-dev.yml` L45–112 逐行确认属实；GHCR 预热镜像不存在；容器曾 stop；plan §3.4 禁止 hosted 全冷构建 | workflow 诚实改名 + D-09 改判 |
| P0-2 four-step.sh | `--skip-build`/无 `--sdk-env` 时打印 SKIPPED 但仍输出 `FOUR_STEP_OK steps=1,2,3,4` | `scripts/dev/four-step.sh` L87–124 确认：skip 分支不记计数，末尾无条件 `FOUR_STEP_OK steps=1,2,3,4` | 引入 executed_steps + PARTIAL + 非 0 + 负向测试 |
| P1 D-01 | recipetool/devshell/宿主 quilt 未取证 | 实测：source eSDK 后 `devtool`/`recipetool` 在 PATH（esdk-tools），但 `recipetool --help`/`create` 均退出 1（依赖 tinfoil/build env）；宿主 `quilt --version`=0.69 可用；devshell 交互式 plan §M1-S2 明确不跑 | recipetool 标"eSDK 内不可用"，devshell 保持 UNVERIFIED，补宿主 quilt 证据；D-01 改判部分通过 |
| P1 D-02 | ide-sdk 本 pin UNAVAILABLE 却写通过 | RV-M1-S2 §3.4 记录 `IDE_SDK_UNAVAILABLE`，与审计一致 | 登记偏离，D-02 改判部分通过 |
| P1 D-08 | test_world 未跑却写通过 | RV-M1-S4 §3.2 记录 test_world 8G 沙箱卡住标 PARTIAL，核心用例全绿 | 明确 test_world 不纳入 M1 判据（或标 PARTIAL），D-08 改判部分通过 |

## 3. 方案设计

### 3.1 P0-2：`four-step.sh` 跳过计数（可完全修复）

- 新增 `EXECUTED_STEPS=""` 与 `ALLOW_PARTIAL=0`、`--allow-partial` 参数。
- `run_step()` 成功时追加步骤号到 `EXECUTED_STEPS`；`STEP_1_SKIPPED`/`STEP_2_SKIPPED` 分支**不追加**。
- 结尾判定：
  - 若 `EXECUTED_STEPS` 恰为 `1,2,3,4`（全部真实执行）→ `FOUR_STEP_OK steps=1,2,3,4`，rc=0；
  - 否则 → `FOUR_STEP_PARTIAL steps=<实际> skipped=<...>`：
    - 无 `--allow-partial` → rc=1（**不得作为 D-09 证据**）；
    - 有 `--allow-partial` → rc=0 但显式 PARTIAL、附 `NOTE: partial run, NOT valid D-09 evidence`。
- 负向测试：`bash four-step.sh --skip-build --image <fake> --binary <fake> --allow-partial` → 必须输出 `FOUR_STEP_PARTIAL` 且 steps 不含 1；不给 `--allow-partial` → rc=1。
- 正向：不跳步的全四步（本地已有真实环境时）仍可输出 `FOUR_STEP_OK`；本轮无全冷构建，不强求重跑。

### 3.2 P0-1：CI 诚实化 + D-09 改判（不伪造 E2E）

- `.github/workflows/m1-dev.yml`：
  - `name:` 改为 `M1 dev platform (CI framework)`；
  - `build-dev` job 的步骤名 `Build job framework` 保留，明确 `FRAMEWORK_ONLY`；
  - `four-step` job 步骤名改为 `Check four-step evidence (framework, NOT E2E)`，输出显式标注 `CI_FRAMEWORK_ONLY_NOT_E2E`、`NO_BITBAKE_NO_DEPLOY_NO_GDBSERVER_ON_RUNNER`；
  - 保留 gate 真实检查（gate.sh/check-vars.sh/bash -n）——这些是真实通过的。
- `acceptance.md` D-09 改为 `部分通过（仅 CI 框架，非四步 E2E）`：gate 静态门禁 + 资源打印 + 3/3 green 属实；四步 E2E 未在任何 CI run 中执行，D-09 出口句未达成。
- `m1.0` tag message 的 "four-step CI 3/3 green" 由 `m1.1` acceptance 明确更正为过度表述，tag 本身不动。

### 3.3 P1：D-01/D-02/D-08 口径

- D-01 → `部分通过`：
  - 已验：宿主 devtool add/modify/build（S2）、目标镜像 gdbserver/perf/strace/trace-cmd（S1）、宿主 quilt `--version`=0.69（本轮补证）；
  - 未验/不可用：recipetool（eSDK 内 `--help`/`create` 退出 1，需 build env）、devshell/python devshell（交互式，plan §M1-S2 不跑，UNVERIFIED）、宿主 quilt 的完整 patch 流程（仅 `--version` 取证，标"可用性已验/流程未跑"）。
- D-02 → `部分通过`：eSDK 构建/安装/cross 编译可用；`ide-sdk` 本 pin `IDE_SDK_UNAVAILABLE`，登记偏离（见 §3.4）。
- D-08 → `部分通过`：核心用例（parse/readme/security/signatures 等）+ 负向坏层属实；`test_world` 未跑，明确"不纳入 M1 判据（8G 沙箱资源受限，RESOURCE_PARTIAL）"。

### 3.4 偏离登记

新增 `docs/m1/deviations.md`（M1 级，仿 M0 的 `docs/m0/deviations.md`），登记：
- DEV-M1-001：`recipetool` 在 eSDK 内不可用（依赖 bitbake build env），D-01 该子项 UNVERIFIED；
- DEV-M1-002：`devtool ide-sdk` 本 pin `IDE_SDK_UNAVAILABLE`，D-02 该子项 UNVERIFIED；
- DEV-M1-003：hosted runner 无预热缓存 + plan §3.4 禁全冷构建，CI 不跑四步 E2E，D-09 部分通过。

### 3.5 追溯与验收更新

- `docs/m1/acceptance.md`：新增"m1.1 更正"章节，D-09/D-01/D-02/D-08 改判并写明 m1.0 过度结论；保留原 v1.0 行作历史，不篡改。
- `docs/m1/traceability.md`：更新上述 4 项状态为"部分通过"并指向审计与设计。

## 4. 失败模式与检测

| # | 失败模式 | 检测信号 | 处理 |
|---|---|---|---|
| F1 | four-step 跳过仍报 OK | 负向测试 `--skip-build --allow-partial` 输出 `FOUR_STEP_OK` | 修 executed_steps 判定，重测直到 PARTIAL |
| F2 | CI 改名后仍被当四步 E2E | acceptance 仍写 D-09 通过 | 改判为部分通过，明确 NOT E2E |
| F3 | recipetool 被误写成可用 | acceptance 写 recipetool 已验 | 标 eSDK 内不可用，登记偏离 |
| F4 | 误移动 m1.0 tag | `git rev-parse m1.0` 变化 | tag 冻结；release-m1 仅快进；无 force |
| F5 | 校验脚本漂移 | gate/check-vars 非 0 | 新增脚本不改受保护变量；复跑 drift=0 |
| F6 | 大文件/token 入库 | evidence 体积、grep token | 只入文本；一次性凭据 |

## 5. 验收命令与期望输出

```bash
bash -n scripts/dev/four-step.sh scripts/dev/*.sh scripts/ci/*.sh
# four-step 负向（跳过必须 PARTIAL）
bash scripts/dev/four-step.sh --skip-build --image /tmp/no --binary /tmp/no --allow-partial 2>&1 | grep -E 'FOUR_STEP_PARTIAL|FOUR_STEP_OK'
# 期望：FOUR_STEP_PARTIAL steps=...，且无 FOUR_STEP_OK
# 无 --allow-partial -> rc=1
# workflow 改名：grep 'name: M1 dev platform (CI framework)' .github/workflows/m1-dev.yml
bash scripts/gate.sh && bash scripts/check-vars.sh   # GATE_PASS / VARS_OK drift=0
```

**证据要求**：four-step 负向/正向原始输出；workflow 改名 diff；recipetool 不可用与 quilt 可用原始输出；acceptance/traceability/deviations 改判 diff；`m1.1` tag 与 `release-m1` 指向同一提交、未 force、`m1.0` 未动。

## 6. 回滚

删除 `S6-m11-correction.md`、`RV-M1-S6.md`、`deviations.md`，撤销 four-step.sh / workflow / acceptance / traceability 的改动即可；`m1.1` tag 与 `release-m1` 若已打，回滚需删除本地 ref（远端未 push 前）或说明"m1.1 为更正版，不撤销"。不改 S0–S5 脚本/证据、不改 M0/tag、不建 M2、不动 `m1.0`。

## 7. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 m1.1 审计修正设计：P0-1/D-09 CI 诚实化、P0-2 four-step 跳过计数、P1 D-01/02/08 口径、偏离登记、tag 不动走 m1.1；含审计前探测事实 | zeek.zhao |
