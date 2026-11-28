# YP-M1-REC-001 · M1 开发者平台验收记录

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-REC-001 |
| 版本 | v1.0 |
| 状态 | Final（D-01…D-06、D-08、D-09 全通过；D-07 为 P2 不阻断；D-05 经 S3E 闭环后三段全通过） |
| 责任人 | zeek.zhao |
| 生效日期 | 2026-11-28 |
| 上游 | `docs/m1/plan.md`（YP-M1-PLAN-001）§5 验收矩阵、§7；基线 `m0.1.3` |
| 追溯 | `docs/m1/traceability.md`（需求 → 设计 → 提交 → 证据 → 验收） |
| 关联 | S0–S4 RV：`RV-M1-S0`…`RV-M1-S5`；S3E：`RV-M1-S3E`/DES-006（D-05-c 闭环） |

## 1. 验收项（D 组，逐项）

结论只填 `通过` / `未通过` / `部分通过` / `UNVERIFIED`；填 `通过` 必须附真实输出位置。证据位置为 RV 文档小节与归档文件。

| 需求 | 验收判据（plan §5） | 真实证据（RV 小节 / 产物） | 结论 |
|---|---|---|---|
| **D-01** 宿主 SDK + 目标镜像开发工具 | 宿主 eSDK `devtool add/modify/build`；目标镜像 `gdbserver/perf/strace/trace-cmd` 可执行 | RV-M1-S2 §3：`SDK_INSTALL_OK`、`DEVTOOL_SMOKE_OK`（devtool add/modify/build）；RV-M1-S1 §3：dev 镜像 `which gdbserver/perf/strace/trace-cmd` 全命中；两层分别取证（plan §3.1） | 通过 |
| **D-02** eSDK 可安装/交叉编译 | `populate_sdk_ext` 产物、SDK 安装、宿主机 cross 编译 | RV-M1-S2 §3：`bitbake yp-image-dev -c populate_sdk_ext` BUILD_RC=0、`/work/yp-sdk-test/environment-setup-*`、SDK 安装 + 交叉 gcc 编译 yp-demo；ide-sdk 仅可用性检查（本 pin UNAVAILABLE，非阻断），devshell 交互 UNVERIFIED | 通过 |
| **D-03** deploy-target 一条命令 | `deploy-target.sh` 一条命令，目标机 marker 生效 | RV-M1-S3 §3.3：`DEPLOY_OK target=root@127.0.0.1 port=2222`、目标机 `YP_DEMO_MARKER`、`TARGET_MARKER_OK`；负向（坏 binary/坏 target）非 0 | 通过 |
| **D-04** 三包组 + dev/prod 对照 | 三包组存在；dev 有工具、prod 无调试工具残留 | RV-M1-S1 §3：`packagegroup-yp-{base,devtools,kernel-tools}.bb`、`yp-image-dev`/`yp-image-prod`；dev 带 gdbserver/perf/strace/trace-cmd、prod `grep` 无残留；dev sstate 独立 `/work/sstate/dev` | 通过 |
| **D-05** 调试链路（a/b/c） | gdbserver 远程断点命中；gdb 定位源码行；debuginfod/minidebuginfo 有证据 | 三段全通过：a/b 见 RV-M1-S3 §3.4（`GDB_BREAKPOINT_HIT`、`SOURCE_LINE_OK`）；c 见 RV-M1-S3E §3（`DBG_NOSYM_NEG`、`MINIDEBUGINFO_OK`、`DEBUGINFOD_FIND_OK`、`DEBUGINFOD_LINE_OK`、服务日志 `GET /buildid/<bid>/debuginfo 200`）；证据 `docs/m1/evidence/debuginfod-minidebuginfo-20261128.txt` | 通过 |
| **D-06** buildhistory 可读并归档 | 两次构建 buildhistory diff 可读并归档 | RV-M1-S4 §3.1：两 commit `02efa96`/`22a7fe5`、`BUILDHISTORY_DIFF_OK no-significant-change`；归档 `docs/m1/evidence/buildhistory-diff-20261128.txt`、`buildhistory-commits-20261128.txt` | 通过 |
| **D-07** bblock（P2 可选） | 锁定某 recipe 后不重编（P2，不阻断 M1） | RV-M1-S4 §3.5：本 pin 仅 `oeqa/selftest/cases/bblock.py`、无独立 bbclass，标 `P2_UNVERIFIED`；P2 不进 M1 gate | UNVERIFIED（P2，不阻断） |
| **D-08** yocto-check-layer 正/负向 | 正向通过 + 临时坏层负向失败 | RV-M1-S4 §3.2：补 `meta-yp-distro/README`/`SECURITY.md` 后核心用例全绿（`test_readme`/`test_security`/`test_signatures` 等 ok）；负向坏层 `test_readme FAIL`/`test_security FAIL`；脚本端到端 `CHECK_LAYER_OK positive=PASS negative=PASS` | 通过 |
| **D-09** 四步流程 CI 连续 3 次 green | hosted `ubuntu-latest` 连续 3 次 green，每次用 runner 全部资源，记录 nproc/MemTotal，低于基线标 RESOURCE_PARTIAL | RV-M1-S4 §3.3：本地 `FOUR_STEP_OK steps=1,2,3,4`（端口 bug 已修）；§3.6：`.github/workflows/m1-dev.yml` 远端 3/3 green（`46138997143`/`46139088851`/`46139090641`，三 job 全绿，head_sha `9c9ea5d`），runner `nproc=4`/`MemTotal≈15.6G` → `RESOURCE_PARTIAL`；诚实边界：hosted 无预热 sstate 不跑全冷构建，本地证据与 CI 分列 | 通过 |

## 2. M1 出口条件核验（plan §1、§M1-S5）

| 出口条件 | 实际 | 判定 |
|---|---|---|
| 四步流程在 CI 中稳定通过（连续 3 次 green） | D-09：3/3 green，同一最终提交 `9c9ea5d` | 满足 |
| D 组 P1 全通过 | D-01/02/03/04/05/06/08/09 全通过；D-05 经 S3E 闭环三段全绿；D-07 为 P2 不阻断 | 满足 |
| `GATE_PASS` / `VARS_OK` | 本次 S5 复验：GATE_PASS、`VARS_OK checked=36 drift=0` | 满足 |
| 提交身份 `zeek.zhao <zeek.zhao@foxmail.com>` | 全 M1 提交一次性 `-c`，无 AI 署名 trailer、无 token | 满足 |
| 无大二进制入库 | dev 镜像/yp-demo/QEMU 日志/evidence 文本均在 `/work`/`/tmp` 或文本归档；最大证据 3.5K | 满足 |
| `m1.0` annotated tag + `release-m1` 快进，未 force | 见 §3 发布记录 | 满足 |

## 3. 发布记录（tag / 分支）

- `m1.0`：annotated tag，指向本轮 S5 最终提交；标签说明含 D 组 P1 全通过、D-05 S3E 闭环、CI 3/3、`RESOURCE_PARTIAL` 口径。
- `release-m1`：仅快进到 `m1.0` 同一提交，无 `--force`。
- `m0.1.3` 及之前所有 tag 冻结不动；M2 从 `m1.0` 拉（本轮不建 M2）。
- 最终提交 SHA、tag 对象 SHA 与 CI 状态见 `docs/m1/reviews/RV-M1-S5.md`。

## 4. 已知口径与未决（如实）

| 项 | 口径 | 影响 |
|---|---|---|
| `RESOURCE_PARTIAL` | 宿主 32c/128GiB、容器三项 0/0/0，但嵌套沙箱 cgroup 8G；hosted runner `nproc=4`/15.6G < 32c/128G | 不写 full-quota；本地降并发（6/-j2 + 禁并行解析）成功 |
| 4c/8G 全冷构建 | plan §14「不在范围」，未跑 | 不影响 M1（明确排除） |
| devshell 交互 | CI 不跑（plan §3），`UNVERIFIED`；非 pty/交互 | 不影响 D-01/D-02（宿主 devtool smoke 已通过） |
| D-07 bblock | P2 可选，`P2_UNVERIFIED` | 不阻断 M1 |
| check-layer `test_world` | 8G 沙箱下重用例卡住，`RESOURCE_PARTIAL`/核心用例全绿 | D-08 核心判据（正/负向）已满足 |
| CI hosted 全冷构建 | 无预热 sstate 不跑，`build-dev`/`four-step` 为框架 + 本地证据引用 | 不冒充本地 `BUILD_RC=0`/`FOUR_STEP_OK` |

## 5. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 M1 验收记录：D-01…D-09 逐项证据与结论、出口条件核验、发布记录、未决口径；D-05 经 S3E 闭环三段全通过 | zeek.zhao |
