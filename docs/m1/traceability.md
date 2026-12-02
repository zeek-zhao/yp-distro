# 追溯矩阵 YP-M1-REC 附录 · 需求 → 设计 → 提交 → 证据 → 验收

> 维护规则：新增设计或修复提交后同步更新本表；评审中本表与代码不一致直接打回。
> 需求编号来自 PRD D 组（M1 开发者平台）；证据列只写「命令 / 输出位置」，不写无依据结论。
> 状态取值：`已验证` / `部分通过` / `UNVERIFIED（P2 不阻断）`。

| 需求 | 设计 | 实现提交 | 验证证据（命令 / 产物路径 / RV 小节） | 验收行 | 状态 |
|---|---|---|---|---|---|
| D-01 宿主 SDK + 目标镜像工具 | DES-002（S1/S2）§3.1；DES-007 §3.3 | `885a04d`（S1）、`98b5ef5`（S2）、m1.1；M1.3 pty 证据 | `DEVTOOL_SMOKE_OK`（S2）、目标工具全命中（S1）、`quilt --version`=0.69；M1.2 补证 `recipetool --help`/`create` rc=0（DEV-M1-001 根因=eSDK 裸 shell 未初始化 build env）；**M1.3 补证 devshell/python devshell 真 pty：`bitbake -c devshell m4` 生成 `exec pseudo bash`，pexpect 真 pty 得真实 shell 提示 + `DEVSHELL_PTY_OK` + `PY_DEVSHELL_OK` + rc=0（evidence/devshell-pty-20261201.txt）** | D-01 | 通过（M1.3；全部子项补证） |
| D-02 eSDK 可安装/交叉编译 | DES-003（S2）；DES-007 §3.3 | `98b5ef5`、m1.1 | RV-M1-S2 §3：`populate_sdk_ext` BUILD_RC=0、SDK 安装 + 交叉 gcc；**M1.3 根因确凿：ide-sdk 仍 `IDE_SDK_UNAVAILABLE`（rc=2）——`ide_sdk.py` 在 eSDK 存在，但本 pin 上游 `register_commands()` 首行 `if context.fixed_setup: return` 使 eSDK 下不注册（evidence/ide-sdk-20261201.txt）；保留 DEV-M1-002，不 hack** | D-02 | 部分通过（本 pin 上游 eSDK 不提供 ide-sdk；2026-12-02 人类选 A 接受偏离，DEV-M1-002 关闭） |
| D-03 deploy-target 一条命令 | DES-004（S3）§3.2 | `b858798` | RV-M1-S3 §3.3：`DEPLOY_OK`、`YP_DEMO_MARKER`、`TARGET_MARKER_OK`；负向非 0 | D-03 | 已验证 |
| D-04 三包组 + dev/prod 对照 | DES-002（S1） | `885a04d` | RV-M1-S1 §3：三 packagegroup + 两 image；dev 带工具、prod 无残留；dev sstate `/work/sstate/dev` 隔离 | D-04 | 已验证 |
| D-05-a 远程断点命中 | DES-004（S3）§3.3 | `b858798` | RV-M1-S3 §3.4：`gdb-connect.sh --break yp_demo_main` → `GDB_BREAKPOINT_HIT`；负向坏符号非 0 | D-05 | 已验证 |
| D-05-b 源码行（本地 -g） | DES-004（S3）§3.3 | `b858798` | RV-M1-S3 §3.4：`SOURCE_LINE_OK`（list 源实行 + Breakpoint 行） | D-05 | 已验证 |
| D-05-c debuginfod/minidebuginfo | DES-006（S3E）§3 | `3ddbdc4` | RV-M1-S3E §3 + `docs/m1/evidence/debuginfod-minidebuginfo-20261128.txt`：`DBG_NOSYM_NEG`/`MINIDEBUGINFO_OK`/`DEBUGINFOD_FIND_OK`/`DEBUGINFOD_LINE_OK`、服务日志 `GET /buildid/<bid>/debuginfo 200` | D-05 | 已验证（原 UNVERIFIED 升级） |
| D-06 buildhistory diff 归档 | DES-005（S4）§3.1 | `9c9ea5d` | RV-M1-S4 §3.1：两 commit `02efa96`/`22a7fe5`、`BUILDHISTORY_DIFF_OK`；`docs/m1/evidence/buildhistory-{diff,commits}-20261128.txt` | D-06 | 已验证 |
| D-07 bblock（P2） | DES-005（S4）§D-07 | `9c9ea5d` | RV-M1-S4 §3.5：本 pin 无独立 bbclass、仅 selftest，`P2_UNVERIFIED`；P2 不进 gate | D-07 | UNVERIFIED（P2 不阻断） |
| D-08 check-layer 正/负向 + 进 CI | DES-005（S4）§3.2；DES-007 §3.3；RV-M1-AUDIT-003 | `9c9ea5d`、m1.1；M1.4：`scripts/ci/check-layer-ci.sh` + `m1-dev.yml` `check-layer` job | 本地证据保留：RV-M1-S4 §3.2 核心用例 ok、负向坏层 FAIL、`CHECK_LAYER_OK positive=PASS negative=PASS`；判据=核心用例正/负向（DES-005 §2.2，test_world 非必过项）；M1.2 附加补证 `bitbake -S none world` 本地 32c/128G rc=0（2007 recipes/0 errors，evidence/test-world.log），非 CI、不作 CI 证据。**M1.4 CI（实测回填）**：正常 run id `46668456062`（push，sha `24dcac3`，gate+check-layer+e2e 全 success；check-layer job `142716854030` 日志实证 `CHECK_LAYER_OK positive=PARTIAL negative=PASS`、`core_ok=7/7`、`CHECK_LAYER_CI_OK positive=PARTIAL negative_control=REJECTED`，来自 hosted runner）；负向注入 run id `46668524068`（`workflow_dispatch negative_control=true`，sha `24dcac3`，gate+e2e success 但 check-layer job `142717117020` 按预期 **failure**；日志实证 `NEGATIVE_CONTROL_INJECTED`、`CASE test_readme -> FAIL`、`CHECK_LAYER_CI_FAIL ... fail_cases=[test_readme]`，指出用例/位置，不作 green 证据）。判据按 PRD「层自检进 CI」含 job 实跑 + 非零失败 | D-08 | 通过（M1.4 CI 实证；M1.3 按旧判据核心满足） |
| D-09 四步 CI 3 次 green | DES-005（S4）§3.3/3.4；DES-007 §3.2；DES-008（S7） | `9c9ea5d`、`f881748`（历史框架）；`f8e07b4`（收口：瘦身镜像+GHCR_PAT+workflow 修复） | 连续 3 次真实 CI run（`46407896191`/`46407906639`/`46410225982`，同一 HEAD `f8e07b4`）gate+e2e 全 green，四步真跑，`FOUR_STEP_OK` 来自 CI 日志；acceptance v1.3 §9、RV-M1-S7 v1.2 §3.3b | D-09 | 通过（M1.2 收口，D-09 闭环） |
| S0 QEMU 启动基线（M1 前置） | DES-S0（S0） | `db91de3` | RV-M1-S0：`BOOT_OK`/`QEMU_SMOKE_OK`、串口 login 行、TCG 9–10s、超时无残留、负向非 0 | —（前置） | 已验证 |
| m1.0 发布 | S5 | 见 RV-M1-S5 | `docs/m1/reviews/RV-M1-S5.md`：annotated tag + `release-m1` 快进、GATE/VARS、CI（D-09 结论已被审计更正） | §3 发布 | 已验证（D-09 结论见更正） |
| m1.1 审计更正发布 | S6（DES-007/RV-M1-S6） | m1.1（本轮） | `docs/m1/reviews/RV-M1-S6.md`：four-step 计数修复负向测试、workflow 改名 CI framework、acceptance/deviations 改判、`m1.0` 不动、`release-m1` 快进 | §6 更正 | 已验证 |

## 状态说明

- D-05-c 在 S3（DES-004）时为 UNVERIFIED、留 M1.1；S3E（DES-006）用本地 debuginfod 服务 + minidebuginfo 注入实测闭环，本表据实升级为「已验证」，S3 当时结论未被篡改（见 RV-M1-S3 §3.5 追记、plan §7 追记）。
- D-07 为 P2 可选（plan §M1-S4、§5），`UNVERIFIED（P2 不阻断）` 不影响 M1 全 P1 判定。
- 所有 CI/资源结论按 plan §3.4 口径：`RESOURCE_PARTIAL`，hosted runner 不跑全冷构建，本地证据与 CI 分列。
- **m1.1 审计更正（RV-M1-AUDIT-001 / DES-007）**：D-01/02/08/09 由「已验证」更正为「部分通过」——D-09 CI 只跑框架非四步 E2E、D-01 recipetool/devshell 子项未取证、D-02 ide-sdk 本 pin 不可用、D-08 test_world 未跑（明确不纳入 M1 判据）。S0–S5 原始证据未被篡改，只追加更正；偏离见 `docs/m1/deviations.md`。`m1.0` 出口句"四步流程在 CI 稳定通过"按诚实口径记未达成。
