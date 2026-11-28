# 追溯矩阵 YP-M1-REC 附录 · 需求 → 设计 → 提交 → 证据 → 验收

> 维护规则：新增设计或修复提交后同步更新本表；评审中本表与代码不一致直接打回。
> 需求编号来自 PRD D 组（M1 开发者平台）；证据列只写「命令 / 输出位置」，不写无依据结论。
> 状态取值：`已验证` / `部分通过` / `UNVERIFIED（P2 不阻断）`。

| 需求 | 设计 | 实现提交 | 验证证据（命令 / 产物路径 / RV 小节） | 验收行 | 状态 |
|---|---|---|---|---|---|
| D-01 宿主 SDK + 目标镜像工具 | DES-002（S1/S2）§3.1 两层解释 | `885a04d`（S1）、`98b5ef5`（S2） | RV-M1-S2 §3：`SDK_INSTALL_OK`/`DEVTOOL_SMOKE_OK`（devtool add/modify/build）；RV-M1-S1 §3：`which gdbserver/perf/strace/trace-cmd` 全命中 | D-01 | 已验证 |
| D-02 eSDK 可安装/交叉编译 | DES-003（S2） | `98b5ef5` | RV-M1-S2 §3：`populate_sdk_ext` BUILD_RC=0、`/work/yp-sdk-test/environment-setup-*`、SDK 安装 + 交叉 gcc；ide-sdk 本 pin UNAVAILABLE（非阻断）、devshell UNVERIFIED | D-02 | 已验证 |
| D-03 deploy-target 一条命令 | DES-004（S3）§3.2 | `b858798` | RV-M1-S3 §3.3：`DEPLOY_OK`、`YP_DEMO_MARKER`、`TARGET_MARKER_OK`；负向非 0 | D-03 | 已验证 |
| D-04 三包组 + dev/prod 对照 | DES-002（S1） | `885a04d` | RV-M1-S1 §3：三 packagegroup + 两 image；dev 带工具、prod 无残留；dev sstate `/work/sstate/dev` 隔离 | D-04 | 已验证 |
| D-05-a 远程断点命中 | DES-004（S3）§3.3 | `b858798` | RV-M1-S3 §3.4：`gdb-connect.sh --break yp_demo_main` → `GDB_BREAKPOINT_HIT`；负向坏符号非 0 | D-05 | 已验证 |
| D-05-b 源码行（本地 -g） | DES-004（S3）§3.3 | `b858798` | RV-M1-S3 §3.4：`SOURCE_LINE_OK`（list 源实行 + Breakpoint 行） | D-05 | 已验证 |
| D-05-c debuginfod/minidebuginfo | DES-006（S3E）§3 | `3ddbdc4` | RV-M1-S3E §3 + `docs/m1/evidence/debuginfod-minidebuginfo-20261128.txt`：`DBG_NOSYM_NEG`/`MINIDEBUGINFO_OK`/`DEBUGINFOD_FIND_OK`/`DEBUGINFOD_LINE_OK`、服务日志 `GET /buildid/<bid>/debuginfo 200` | D-05 | 已验证（原 UNVERIFIED 升级） |
| D-06 buildhistory diff 归档 | DES-005（S4）§3.1 | `9c9ea5d` | RV-M1-S4 §3.1：两 commit `02efa96`/`22a7fe5`、`BUILDHISTORY_DIFF_OK`；`docs/m1/evidence/buildhistory-{diff,commits}-20261128.txt` | D-06 | 已验证 |
| D-07 bblock（P2） | DES-005（S4）§D-07 | `9c9ea5d` | RV-M1-S4 §3.5：本 pin 无独立 bbclass、仅 selftest，`P2_UNVERIFIED`；P2 不进 gate | D-07 | UNVERIFIED（P2 不阻断） |
| D-08 check-layer 正/负向 | DES-005（S4）§3.2 | `9c9ea5d` | RV-M1-S4 §3.2：补 README/SECURITY 后核心用例 ok、负向坏层 FAIL、`CHECK_LAYER_OK positive=PASS negative=PASS`；`meta-yp-distro/README`、`SECURITY.md` | D-08 | 已验证 |
| D-09 四步 CI 3 次 green | DES-005（S4）§3.3/3.4 | `9c9ea5d`（CI）、`f881748`（记录） | RV-M1-S4 §3.3：本地 `FOUR_STEP_OK`；§3.6：`.github/workflows/m1-dev.yml` 3/3 green（`46138997143`/`46139088851`/`46139090641`）、`RESOURCE_PARTIAL` | D-09 | 已验证 |
| S0 QEMU 启动基线（M1 前置） | DES-S0（S0） | `db91de3` | RV-M1-S0：`BOOT_OK`/`QEMU_SMOKE_OK`、串口 login 行、TCG 9–10s、超时无残留、负向非 0 | —（前置） | 已验证 |
| m1.0 发布 | S5（本轮） | 见 RV-M1-S5 | `docs/m1/reviews/RV-M1-S5.md`：annotated tag + `release-m1` 快进、GATE/VARS、CI | §3 发布 | 已验证 |

## 状态说明

- D-05-c 在 S3（DES-004）时为 UNVERIFIED、留 M1.1；S3E（DES-006）用本地 debuginfod 服务 + minidebuginfo 注入实测闭环，本表据实升级为「已验证」，S3 当时结论未被篡改（见 RV-M1-S3 §3.5 追记、plan §7 追记）。
- D-07 为 P2 可选（plan §M1-S4、§5），`UNVERIFIED（P2 不阻断）` 不影响 M1 全 P1 判定。
- 所有 CI/资源结论按 plan §3.4 口径：`RESOURCE_PARTIAL`，hosted runner 不跑全冷构建，本地证据与 CI 分列。
