# YP-M1-RV-007 · M1-S5 验收、追溯与 m1.0 发布评审

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-RV-007 |
| 版本 | v1.0（设计评审 + 验收汇总 + 发布记录） |
| 评审对象 | M1-S5 交付：`docs/m1/acceptance.md`、`docs/m1/traceability.md`、本评审；`m1.0` annotated tag + `release-m1` 快进 |
| 评审人 | zeek.zhao |
| 评审日期 | 2026-11-28 |
| 关联 | `docs/m1/plan.md` §M1-S5 §5 §6 §7；S0–S4 RV + S3E RV-M1-S3E；DES-006（D-05-c 闭环） |
| 结论 | S5 通过（Q1–Q4）：D-01…D-06、D-08、D-09 全通过，D-05 经 S3E 三段闭环，D-07 为 P2 不阻断；四步 CI 3/3 green；GATE_PASS / VARS_OK drift=0；m1.0 annotated tag + release-m1 快进，未 force，m0.1.3 及之前 tag 不动 |

## 1. 四问自评

**Q1 覆盖需求**：plan §M1-S5 交付四项——验收记录（`acceptance.md` D-01…D-09 逐项）、追溯矩阵（`traceability.md` 需求→设计→提交→证据→验收）、四问评审（本文）、`m1.0` annotated tag + `release-m1` 快进——全部落地。验收矩阵 §5 的 9 项 D 需求逐项给出证据位置与结论；D-07 按 plan 标 P2 不阻断；结算不越界（不打 M2、不改 M0/M0.1 结论与 tag、不 force）。✅

**Q2 真实证据**：所有结论引用 S0–S4 与 S3E 的 RV 小节真实输出（`BOOT_OK`、`SDK_INSTALL_OK`/`DEVTOOL_SMOKE_OK`、`DEPLOY_OK`/`YP_DEMO_MARKER`、`GDB_BREAKPOINT_HIT`/`SOURCE_LINE_OK`、`D05C_OK`/`DEBUGINFOD_LINE_OK`、`BUILDHISTORY_DIFF_OK`、`CHECK_LAYER_OK`、`FOUR_STEP_OK`、CI 3/3 run id），并附归档证据文件路径。无「未跑也通过」：devshell 交互、D-07、4c/8G 全冷构建、hosted 全冷构建均如实标 UNVERIFIED 或不适用。✅

**Q3 失败处理与边界**：D-05-c 曾 UNVERIFIED（DES-004），按 plan §7 第 4 条先闭环（DES-006/S3E）再收口，未绕过；D-06 用 `git diff` 替代 oe-core `buildhistory-diff`（沙箱 source 提前退出）如实说明；D-08 `test_world` 卡住标 PARTIAL 不冒充全绿；CI `build-dev`/`four-step` 为框架 + 本地证据引用，不冒充 hosted 全冷构建；`RESOURCE_PARTIAL` 口径贯穿。✅

**Q4 回滚与卫生**：S5 只新增 3 篇文档 + 2 个 ref（tag/branch）；回滚 = 删文档 + 删本地 tag/branch（远端未 push 前），不改任何 S0–S4 代码/证据、不改 M0/tag、不建 M2。提交身份 `zeek.zhao <zeek.zhao@foxmail.com>` 一次性 `-c`；无 token、无大二进制（证据为文本）；GATE_PASS / VARS_OK drift=0。✅

## 2. 验收汇总（详见 acceptance.md §1）

| 需求 | 结论 | 关键证据 |
|---|---|---|
| D-01 宿主 SDK + 目标工具 | 通过 | RV-M1-S2/S1：DEVTOOL_SMOKE_OK + 目标工具全命中 |
| D-02 eSDK | 通过 | RV-M1-S2：populate_sdk_ext + SDK 安装 + 交叉编译 |
| D-03 deploy-target | 通过 | RV-M1-S3 §3.3：DEPLOY_OK + YP_DEMO_MARKER |
| D-04 三包组/dev-prod 对照 | 通过 | RV-M1-S1 §3：dev 有工具/prod 无残留 |
| D-05 调试链路 a/b/c | 通过 | RV-M1-S3 §3.4 + RV-M1-S3E §3：断点/源码行/debuginfod+minidebuginfo 全绿 |
| D-06 buildhistory | 通过 | RV-M1-S4 §3.1：两 commit + diff 归档 |
| D-07 bblock（P2） | UNVERIFIED（不阻断） | RV-M1-S4 §3.5：本 pin 无独立 bbclass |
| D-08 check-layer | 通过 | RV-M1-S4 §3.2：正/负向 + CHECK_LAYER_OK |
| D-09 四步 CI 3/3 | 通过 | RV-M1-S4 §3.6：3 run green + RESOURCE_PARTIAL |

→ D 组 P1（D-01/02/03/04/05/06/08/09）全通过，M1 出口条件满足。

## 3. 门禁与卫生（本次 S5 复验）

- `bash -n scripts/dev/*.sh scripts/ci/*.sh` → SYNTAX_OK；
- `bash scripts/gate.sh` → **GATE_PASS**（G1–G6 全绿）；
- `bash scripts/check-vars.sh` → **VARS_OK checked=36 drift=0**；
- 提交身份 `zeek.zhao <zeek.zhao@foxmail.com>`（一次性 `-c`，不写 git config）；
- 无 token、无大二进制（evidence 为 ≤3.5K 文本，dev 镜像/yp-demo/QEMU 日志均在 `/work`/`/tmp`）。

## 4. 发布记录（如实）

- **最终提交**：`7f771a128b8e501faa302db66f33aa8ad417d8bc`（含 acceptance/traceability/RV-S5）。
- **`m1.0`**：annotated tag（type=`tag`，tag 对象 `97a0cffd…`），指向 `7f771a1`；tag message 含「D 组 P1 全通过、D-05 S3E 闭环、四步 CI 3/3 green、RESOURCE_PARTIAL 口径」。
- **`release-m1`**：新建分支，指向 `7f771a1`，与 `m1.0` 同一提交，无 `--force`。
- **冻结**：`m0.1.3`（`300007e`）、`m0.1.1`、`m0.1`、`m0` 及之前所有 tag 不动；本轮不建 M2。
- **push（实测）**：一次性凭据经临时 askpass 推送 3 个 ref 成功——`f881748..7f771a1 feat-m1-dev-platform`、`* [new tag] m1.0`、`* [new branch] release-m1`；`git ls-remote` 复核三 ref 均指向 `7f771a1`。askpass 临时文件已删除，未写 git config/仓库、未打印 token。
- **CI（实测，如实）**：push 触发 `m1-dev.yml` run `46143486166`（event=push，head_sha=`7f771a1`，head_branch=`feat-m1-dev-platform`），`status=completed`、`conclusion=success`，三 job `gate`/`build-dev`/`four-step` 全 `success`。这是最终提交的**单次** green；D-09 的「连续 3 次 green」判据基于 S4 最终提交 `9c9ea5d` 的 3/3（RV-M1-S4 §3.6），本轮单次不冒充 3/3，两者分列。
- **push 凭据**：一次性 PAT，用完即删，未写 git config/仓库、未打印 token；**建议会话结束后轮换该 PAT**。

## 5. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 M1-S5 评审：四问自评、验收汇总（P1 全通过/D-07 P2 不阻断）、门禁复验、m1.0 + release-m1 发布记录 | zeek.zhao |
