# YP-M1-AUDIT-003 · M1.3 发布后审计（D-08 CI 缺口）

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-AUDIT-003 |
| 版本 | v1.0 |
| 审计对象 | `m1.3` = `f960e8c`；`release-m1` = `f960e8c`；CI `46610117730` |
| 审计日期 | 2026-12-01 |
| 结论 | `m1.3` 标签与 D-01/D-09 证据成立；**D-08 的“通过”不成立**：PRD 要求 check-layer 进 CI，当前 CI 未执行 check-layer。D-02 仍部分通过。M1 仍未全 P1，M2 不应启动 |

## 1. 已验证事实

- `m1.3` annotated tag `d2cdaba` → commit `f960e8c`；`release-m1` 快进到 `f960e8c`，未 force；
- CI `46610117730`（`workflow_dispatch`，head `35247dd`）gate + e2e 全 success；e2e 日志：
  - `PREWARM_IMAGE` 为 `@sha256:2af79497...`，digest 拉取成功；
  - `STEP_{1,2,3,4}_END rc=0`，`FOUR_STEP_OK steps=1,2,3,4`；
- D-01 devshell pty 证据 `docs/m1/evidence/devshell-pty-20261201.txt` 真实（真 pty、`DEVSHELL_PTY_OK`、`PY_DEVSHELL_OK`、rc=0）；
- D-02 `ide-sdk` 根因证据真实：本 pin 上游 `ide_sdk.py::register_commands()` 在 `context.fixed_setup` 下直接 return，eSDK 不注册该子命令。

## 2. 关键发现：D-08 判据被 plan 弱化

PRD D-08 原文（飞书 `PA8kdIhZsoziwvxq3GVcNiVT6mh`）：

> **D-08 层自检进 CI**  
> yocto-check-layer 作为门禁，校验层兼容性与优先级别。  
> P1 验收标准：层引入不合规写法时 CI 失败并指出位置。

当前实现：

- `scripts/ci/check-layer.sh` 存在，正/负向本地实测通过（`CHECK_LAYER_OK positive=PASS negative=PASS`）；
- 但 `.github/workflows/m1-dev.yml` 只有：
  - `gate`：`scripts/gate.sh`、`scripts/check-vars.sh`、`bash -n`；
  - `e2e`：四步流程；
- **没有任何 job/step 调用 `scripts/ci/check-layer.sh`**；
- `scripts/gate.sh` 也不调用 check-layer；
- 因此“层引入不合规写法时 CI 失败并指出位置”没有发生，D-08 的 CI 门禁未落地。

`docs/m1/plan.md` §5 把 D-08 写成“`yocto-check-layer` 正向通过 + 临时坏层负向失败”，**漏掉了 PRD 的“进 CI”**；acceptance v1.4 按 plan 判 D-08 通过，但按 PRD 只能是“部分通过（本地通过，CI 未接）”。这是需求追溯缺口，不是实现脚本缺失。

## 3. 次要发现

| # | 项 | 事实 | 影响 |
|---|---|---|---|
| F1 | `acceptance` §2 `GATE_PASS` 仍写“本次 S5 复验” | M1.3 文档未同步为 S9/M1.4 口径 | 低，文字漂移 |
| F2 | `acceptance` §4 `devshell 交互` 仍写“CI 不跑，UNVERIFIED” | M1.3 已用 pty 通过；该行未同步 | 中，读者会误判 D-01 |
| F3 | `deviations` 表 DEV-M1-001 历史行仍写“recipetool/devshell UNVERIFIED” | 文末状态表已 Closed，但表内未标 | 低，需看状态表 |
| F4 | `plan` §5 D-08 判据未含 CI | 本次核心缺口 | 高，需改判据 |
| F5 | `m1.3` tag message 写“D-08 check-layer pass” | 与 PRD 的 CI 要求不一致 | 高，但 tag 不移动，由 M1.4 更正 |

## 4. D-02 现状

PRD D-02：

> 构建固定产出 eSDK，支持 devtool ide-sdk 与外部 IDE 集成。  
> 验收：使用 eSDK 在宿主机完成一次 cross 编译并部署到目标机。

- cross 编译 + 部署已通过；
- `devtool ide-sdk` 在本 pin 的 eSDK fixed setup 下不注册；`ide_sdk.py` 存在，但上游显式 `if context.fixed_setup: return`；
- 因此 D-02 只能“部分通过”，除非：
  1. 人类接受 `DEV-M1-002` 作为 M1 偏离；或
  2. 换 pin/提供非 fixed-setup 的 SDK 形态，使 `ide-sdk` 真正可用（工作量和兼容性风险大）。

## 5. 判定

- `m1.3` 是有效发布，但 D-08 的“通过”按 PRD 不成立；
- M1 仍未全 P1：D-08 CI 未接、D-02 偏离未决；
- **M2 不应启动**，先做 M1.4：
  1. 把 check-layer 真正接入 CI（正向 + 坏层负向控制）；
  2. 修 plan/traceability/acceptance 的 D-08 判据；
  3. 由人类决定 D-02 接受偏离还是继续修；
  4. 全有结论后再打 `m1.4`，M2 从 `m1.4` 拉。

具体执行见 `docs/ai/m1.4-d08-ci-prompt.md`。
