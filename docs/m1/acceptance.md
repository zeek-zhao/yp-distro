# YP-M1-REC-001 · M1 开发者平台验收记录

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-REC-001 |
| 版本 | v1.6（M1.4 收口版：D-08 已按 PRD「层自检进 CI」实证通过；D-02 经人类 2026-12-02 改选 **A 接受偏离**，`DEV-M1-002` 关闭但 D-02 仍记部分通过；M1 以「1 项已接受偏离」收口，不写全 P1；见 §12。基于 v1.5） |
| 状态 | M1.4 可发布（D-01/03/04/05/06/08/09 通过；D-02 部分通过，人类接受偏离 A；D-07 P2 不阻断；D-08 CI run `46668456062` green、负向 `46668524068` 按预期 fail；待打 `m1.4` tag、`release-m1` 快进后 M2 立项。**不写“M1 全 P1 通过”**） |
| 责任人 | zeek.zhao |
| 生效日期 | 2026-11-28 |
| 上游 | `docs/m1/plan.md`（YP-M1-PLAN-001）§5 验收矩阵、§7；基线 `m0.1.3` |
| 追溯 | `docs/m1/traceability.md`（需求 → 设计 → 提交 → 证据 → 验收） |
| 关联 | S0–S4 RV：`RV-M1-S0`…`RV-M1-S5`；S3E：`RV-M1-S3E`/DES-006（D-05-c 闭环）；审计 `RV-M1-AUDIT-001`；m1.1 修正 `RV-M1-S6`/DES-007、偏离 `docs/m1/deviations.md` |

## 1. 验收项（D 组，逐项）

结论只填 `通过` / `未通过` / `部分通过` / `UNVERIFIED`；填 `通过` 必须附真实输出位置。证据位置为 RV 文档小节与归档文件。

| 需求 | 验收判据（plan §5） | 真实证据（RV 小节 / 产物） | 结论 |
|---|---|---|---|
| **D-01** 宿主 SDK + 目标镜像开发工具 | PRD D-01 全列项：`devtool/recipetool/devshell/python devshell/quilt` + 目标 `gdbserver/perf/strace/trace-cmd` | 已验：`DEVTOOL_SMOKE_OK`（S2）、目标工具全命中（S1）、宿主 `quilt --version`=0.69（m1.1 实测）；**M1.2 补证**：`recipetool` 在 `oe-init-build-env` build 环境下 `--help` rc=0、`create hello.c` rc=0（DEV-M1-001 根因=eSDK 裸 shell 未初始化 build env）；**M1.3 补证**：devshell/python devshell 用真 pty 非交互 smoke 通过——本 pin eSDK `devtool` 无 `devshell`/`python` 子命令，真实入口为 `bitbake -c devshell m4`（`exec pseudo bash`，recipe 源码目录 + 完整 devshell 环境），pexpect 真 pty 得真实 shell 提示、`pwd`=DEVSHELL_STARTDIR、`DEVSHELL_PTY_OK`、`python3 /tmp/mark.py`→`PY_DEVSHELL_OK`、rc=0（证据 `docs/m1/evidence/devshell-pty-20261201.txt`） | 通过（v1.4；recipetool + devshell/python devshell 子项均补证） |
| **D-02** eSDK 可安装/交叉编译 | `populate_sdk_ext` 产物、SDK 安装、宿主机 cross 编译、`devtool ide-sdk` 可用 | 已验：`populate_sdk_ext` BUILD_RC=0、SDK 安装、交叉 gcc 编译 yp-demo（S2）；**M1.3 根因确凿**：`ide-sdk` 仍 `IDE_SDK_UNAVAILABLE`（rc=2 invalid choice）——`ide_sdk.py` 存在于 eSDK（非裁剪/非 PYTHONPATH 问题），但本 pin 上游 `register_commands()` 首行 `if context.fixed_setup: return`，eSDK 下故意不注册该子命令（bootstrapping 未实现，见 `docs/m1/evidence/ide-sdk-20261201.txt`）；按 prompt §3.2 情形3 保留偏离，不 hack、不把 add/modify/build 写成 ide-sdk 通过 | 部分通过（DEV-M1-002 于 2026-12-02 经人类选 A 接受偏离关闭；ide-sdk 本 pin 上游不提供） |
| **D-03** deploy-target 一条命令 | `deploy-target.sh` 一条命令，目标机 marker 生效 | RV-M1-S3 §3.3：`DEPLOY_OK target=root@127.0.0.1 port=2222`、目标机 `YP_DEMO_MARKER`、`TARGET_MARKER_OK`；负向（坏 binary/坏 target）非 0 | 通过 |
| **D-04** 三包组 + dev/prod 对照 | 三包组存在；dev 有工具、prod 无调试工具残留 | RV-M1-S1 §3：`packagegroup-yp-{base,devtools,kernel-tools}.bb`、`yp-image-dev`/`yp-image-prod`；dev 带 gdbserver/perf/strace/trace-cmd、prod `grep` 无残留；dev sstate 独立 `/work/sstate/dev` | 通过 |
| **D-05** 调试链路（a/b/c） | gdbserver 远程断点命中；gdb 定位源码行；debuginfod/minidebuginfo 有证据 | 三段全通过：a/b 见 RV-M1-S3 §3.4（`GDB_BREAKPOINT_HIT`、`SOURCE_LINE_OK`）；c 见 RV-M1-S3E §3（`DBG_NOSYM_NEG`、`MINIDEBUGINFO_OK`、`DEBUGINFOD_FIND_OK`、`DEBUGINFOD_LINE_OK`、服务日志 `GET /buildid/<bid>/debuginfo 200`）；证据 `docs/m1/evidence/debuginfod-minidebuginfo-20261128.txt` | 通过 |
| **D-06** buildhistory 可读并归档 | 两次构建 buildhistory diff 可读并归档 | RV-M1-S4 §3.1：两 commit `02efa96`/`22a7fe5`、`BUILDHISTORY_DIFF_OK no-significant-change`；归档 `docs/m1/evidence/buildhistory-diff-20261128.txt`、`buildhistory-commits-20261128.txt` | 通过 |
| **D-07** bblock（P2 可选） | 锁定某 recipe 后不重编（P2，不阻断 M1） | RV-M1-S4 §3.5：本 pin 仅 `oeqa/selftest/cases/bblock.py`、无独立 bbclass，标 `P2_UNVERIFIED`；P2 不进 M1 gate | UNVERIFIED（P2，不阻断） |
| **D-08** yocto-check-layer 正/负向 + 进 CI | 正向通过 + 临时坏层负向失败 + **进 CI**（PRD D-08 原文「层自检进 CI；层引入不合规写法时 CI 失败并指出位置」；M1.3 按 plan 旧判据「核心用例正/负向」判定，未含 CI；M1.4 按新判据含 `m1-dev.yml` `check-layer` job 重新判定，见 §11） | **M1.3 结论（旧判据，保留）**：核心判据已满足——正向核心用例（parse/readme/security/signatures 等）全绿 + 负向坏层 `test_readme` FAIL、`CHECK_LAYER_OK positive=PASS negative=PASS`（RV-M1-S4 §3.2）；`test_world` 为附加：M1.2 本地 32c/128G `bitbake -S none world` rc=0、2007 recipes/0 errors（`artifacts/m1/d07-d08/test-world.log`），**非 CI、不作 CI 证据**。**M1.4 更正（RV-M1-AUDIT-003）**：PRD 要求 check-layer 进 CI，m1.3 的 CI 未执行 check-layer，故按 PRD 只能记「部分通过（本地通过，CI 未接）」；M1.4 已补 `check-layer` CI job 并重判（见 §11） | 通过（v1.4，**M1.3 按旧 plan 判据、未含 CI**；PRD 要求 CI，M1.4 重新判定，见 §11） |
| **D-09** 四步流程 CI 连续 3 次 green | hosted `ubuntu-latest` 连续 3 次 green **且真正执行四步 E2E**（build→devtool→deploy→gdbserver） | **M1.2 收口达成**：瘦身预热镜像 12.04G（eSDK sstate symlink 去重 + 裁 linux-yocto.git，`PREWARM_IMAGE_OK`，digest `sha256:2af79497...`）+ repo secret `GHCR_PAT` 解决私有包 403 + workflow 修镜像名 `.rootfs.`/chown；连续 3 次真实 CI run（`46407896191` push / `46407906639` dispatch / `46410225982` dispatch，同一 HEAD `f8e07b4`）**gate + e2e 全 success**，hosted 4c/16G 上四步真跑（Step1 291–338s / Step2 241–395s / Step3 13–17s / Step4 3–4s），`FOUR_STEP_OK steps=1,2,3,4` **来自 CI 日志**（run 日志实证）。见 §9、RV-M1-S7 v1.2 | 通过（v1.3；D-09 闭环） |

## 2. M1 出口条件核验（plan §1、§M1-S5）

| 出口条件 | 实际 | 判定 |
|---|---|---|
| 四步流程在 CI 中稳定通过（连续 3 次 green **且真跑四步 E2E**） | D-09：3 次真实 CI run（`46407896191`/`46407906639`/`46410225982`）gate+e2e 全 green，四步在 hosted 4c/16G 真跑，`FOUR_STEP_OK` 来自 CI 日志（§9） | **达成**（v1.3；M1.2 收口，D-09 闭环） |
| D 组 P1 全通过 | D-01/03/04/05/06/08/09 通过；D-02 仍部分通过（ide-sdk 本 pin 上游 eSDK 不提供，DEV-M1-002 保留）；D-07 P2 不阻断 | **未达成**（仅 D-02 保留偏离；按提示词 §6.2 不打"全 P1 通过"） |
| `GATE_PASS` / `VARS_OK` | 本次 S5 复验：GATE_PASS、`VARS_OK checked=36 drift=0` | 满足 |
| 提交身份 `zeek.zhao <zeek.zhao@foxmail.com>` | 全 M1 提交一次性 `-c`，无 AI 署名 trailer、无 token | 满足 |
| 无大二进制入库 | dev 镜像/yp-demo/QEMU 日志/evidence 文本均在 `/work`/`/tmp` 或文本归档；最大证据 3.5K | 满足 |
| `m1.0` annotated tag + `release-m1` 快进，未 force | 见 §3 发布记录 | 满足 |

## 3. 发布记录（tag / 分支）

- `m1.0`：annotated tag，指向 S5 提交 `7f771a1`；标签说明含"D 组 P1 全通过、four-step CI 3/3 green"——**经审计 RV-M1-AUDIT-001 认定 D-09 为过度结论，tag 保留不动、不改写**。
- `m1.1`：annotated tag，指向更正版最终提交；标签说明含"审计更正、D-09 部分通过（仅 CI 框架）、D-01/02/08 部分通过、m1.0 过度结论更正"。
- `m1.2`：annotated tag，指向 M1.2 收口最终提交（含本文档 v1.3；3 次 CI run 基于同分支代码提交 `f8e07b4`，其后为纯文档收口提交，无代码变更）；标签说明"M1.2 true four-step CI E2E; D-09 closed；3×CI green `46407896191`/`46407906639`/`46410225982`；D-01/02/08 仍部分通过，非全 P1"；按提示词 §6.2 打、push。`m1.0`/`m1.1` 不动。
- `m1.3`：annotated tag，指向 M1.3 剩余 P1 收口最终提交（含本文档 v1.4；CI E2E 复验基于 digest pin 后的 workflow）；标签说明"M1.3 remaining-P1 close; D-01 devshell pty + D-08 check-layer pass; D-02 ide-sdk still partial (this pin eSDK upstream does not register it, DEV-M1-002 kept) — NOT all P1 passed; prewarm image pinned by digest"；按提示词 §6.2 打、push。`m1.0`/`m1.1`/`m1.2` 不动。
- `release-m1`：仅快进到 `m1.3` 同一提交，无 `--force`；`m1.0`/`m1.1`/`m1.2`/`m1.3` 指向不同提交，均保留。
- `m0.1.3` 及之前所有 tag 冻结不动；M2 从 `m1.3` 拉（本轮不建 M2，需人类确认剩余偏离 D-02）。
- `m1.4`：**未打（YP-M1-AI-004 §4 不满足）**。D-08 进 CI 已实证通过，但 D-02 经人类 2026-12-01 选 B「继续修/换 pin」（非接受偏离、非通过），无最终结论；故不打 `m1.4`、`release-m1` 停在 `m1.3`（`f960e8c`）、`m1.0`~`m1.3` 全不动、不启 M2。代码改动在 `feat-m1.4-d08-ci`（`24dcac3`）；见 §11 与 `reviews/DES-D02-ide-sdk-pin.md`。
- tag 对象 SHA、CI 状态与收口见 `docs/m1/reviews/RV-M1-S6.md`、本文 §9（m1.2）与 §10（m1.3）。

## 4. 已知口径与未决（如实）

| 项 | 口径 | 影响 |
|---|---|---|
| `RESOURCE_PARTIAL` | 宿主 32c/128GiB、容器三项 0/0/0，但嵌套沙箱 cgroup 8G；hosted runner `nproc=4`/15.6G < 32c/128G | 不写 full-quota；本地降并发（6/-j2 + 禁并行解析）成功 |
| 4c/8G 全冷构建 | plan §14「不在范围」，未跑 | 不影响 M1（明确排除） |
| devshell 交互 | CI 不跑（plan §3），`UNVERIFIED`；非 pty/交互 | 不影响 D-01/D-02（宿主 devtool smoke 已通过） |
| D-07 bblock | P2 可选，`P2_UNVERIFIED` | 不阻断 M1 |
| check-layer `test_world` | 8G 沙箱下重用例卡住，`RESOURCE_PARTIAL`/核心用例全绿 | D-08 核心判据（正/负向）已满足 |
| CI hosted 全冷构建（**m1.1 历史口径；m1.2 已由 §9 覆盖为 D-09 通过**） | m1.1 时无预热 sstate 不跑，`build-dev`/`four-step-evidence` 为框架 + 本地证据引用；m1.2 已用 12.04G 预热镜像 + GHCR_PAT 在 CI 真跑四步 | 不冒充本地 `BUILD_RC=0`/`FOUR_STEP_OK`；m1.1 当时 D-09 部分通过（DEV-M1-003），m1.2 起 DEV-M1-003/004 已闭环、D-09 通过（见 §9 / RV-M1-S7 §3.3b） |
| four-step.sh 跳过计数（m1.1 修复） | `--skip-build`/无 SDK 时输出 `FOUR_STEP_PARTIAL` 且默认 rc=1；仅 `--allow-partial` 调试可 rc=0 但标 NOT D-09 evidence | 修复审计 P0-2；S4 的 `FOUR_STEP_OK steps=1,2,3,4` 为部分跳过，不再作为四步全过证据 |

## 6. m1.1 审计更正（RV-M1-AUDIT-001 / DES-007）

审计 RV-M1-AUDIT-001 指出 v1.0 把"部分本地证据/框架绿色写成完整验收通过"。经逐项复核，五项发现全部属实，v1.1 更正如下：

| 审计项 | v1.0 结论 | v1.1 更正 | 依据 |
|---|---|---|---|
| P0-1 D-09 | 通过（3/3 green） | 部分通过（仅 CI 框架，非四步 E2E） | workflow job 只 echo + `bash -n`；无预热缓存 + plan §3.4 → CI 无法真跑四步；DEV-M1-003 |
| P0-2 four-step.sh | `FOUR_STEP_OK steps=1,2,3,4`（实为跳过 1/2） | 脚本已修：跳过输出 `FOUR_STEP_PARTIAL` + 非 0；`--allow-partial` 仅调试 | DES-007 §3.1；负向测试 T1/T2/T3 |
| P1 D-01 | 通过 | 部分通过（recipetool/devshell 子项未取证） | eSDK 内 recipetool 退出 1；devshell 交互不跑；DEV-M1-001 |
| P1 D-02 | 通过 | 部分通过（ide-sdk 子项不可用） | 本 pin `IDE_SDK_UNAVAILABLE`；DEV-M1-002 |
| P1 D-08 | 通过 | 部分通过（test_world 未跑，明确不纳入 M1 判据） | RV-M1-S4 §3.2 test_world PARTIAL |

**m1.0 过度结论**：`m1.0` tag message 的"D 组 P1 全通过、four-step CI 3/3 green"中，D-09 一项为过度表述（green 的是框架 job，非四步 E2E）。tag 已推送、按约定不动、不强推；本版 acceptance 与 `docs/m1/deviations.md` 明确更正，不篡改 S0–S5 原始证据。

**M1 出口句状态**：plan §1 的出口句"构建、devshell 改代码、deploy-target、gdbserver 调试四步流程在 CI 中稳定通过" —— 四步各步骤的**本地证据真实存在**，但"在 CI 中稳定通过"未达成；M1 本体功能已实现，出口句按诚实口径记 **未达成**，待 CI 具备真跑四步条件（预热缓存镜像或获准 self-hosted）后重做 D-09 3/3 方可升级。（**以上为 m1.1 当时结论；v1.3 §9 已覆盖为达成**：m1.2 起四步在 CI 真跑、连续 3 次 green，出口句成立。）

## 5. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 M1 验收记录：D-01…D-09 逐项证据与结论、出口条件核验、发布记录、未决口径；D-05 经 S3E 闭环三段全通过 | zeek.zhao |
| v1.1 | 2026-11-28 | 审计更正版：D-09 改判部分通过（仅 CI 框架）、D-01/02/08 改判部分通过；新增 §6 m1.1 更正、deviations 三条、four-step.sh 计数修复、workflow 改名 CI framework；m1.0 过度结论如实记录、tag 不动 | zeek.zhao |
| v1.2 | 2026-11-30 | M1.2 实测回填：预热镜像 18.95G（F2 红线）+ 真四步 workflow 落地；3 次真实 CI run gate success / e2e 拉镜像 403 失败，D-09 仍未达 3/3（不伪造）；D-01 recipetool 子项补证、D-02/08 保留偏离；按 RV-M1-S7 §2 不打 m1.2、release-m1 不动 | zeek.zhao |
| v1.3 | 2026-11-30 | M1.2 收口：瘦身镜像 12.04G + GHCR_PAT 解 403/磁盘，连续 3 次 CI run gate+e2e 全 green（46407896191/46407906639/46410225982），`FOUR_STEP_OK` 来自 CI，D-09 升为通过；D-01/02/08 保留偏离、不写全 P1；打 m1.2、release-m1 快进、M2 不启动（§9） | zeek.zhao |
| v1.4 | 2026-12-01 | M1.3 剩余 P1 收口：F1–F5 文档漂移修（§4/§6/traceability/deviations/plan/workflow 头）；D-01 devshell/python devshell 真 pty 补证通过（evidence/devshell-pty-20261201.txt）；D-02 根因确凿=本 pin 上游 eSDK fixed_setup 不注册 ide-sdk，保留 DEV-M1-002；D-08 判据解释后通过（test_world 本地补证非 CI）；镜像 digest pin；CI 1 次 E2E 复验；打 m1.3（§10） | zeek.zhao |

## 7. M1.2 实测回填（2026-11-30）

> 详细证据见 `docs/m1/reviews/RV-M1-S7.md` v1.1 §3 与设计 `S7-m12-d09-e2e.md` §3.5。本节仅列验收口径结论。

**P0 工件（均已落地）**：预热镜像 `m1-prewarm:m1.2`（18.95G，`PREWARM_IMAGE_OK`，digest `sha256:7eed14ef...`）；`four-step.sh --ci` + `build-demo.sh`（本地负向/正向测试通过）；workflow gate + e2e 真四步改造。**未达 3/3 不是工件缺失，是 hosted 客观约束。**

**D-09 三次真实 run（同一 HEAD `03e547a`）**：

| run id | event | gate | e2e | 失败步骤 |
|---|---|---|---|---|
| 46386622191 | push | success | failure | Pull prewarmed image |
| 46386637785 | workflow_dispatch | success | failure | Pull prewarmed image |
| 46386642534 | workflow_dispatch | success | failure | Pull prewarmed image |

根因：runner `nproc=4`/`MemTotal≈16G`（hosted 4c/16G/14G）；GHCR 包 private + `GITHUB_TOKEN` packages:read 无权读取 → `docker pull` 403；且镜像 18.95G > 14G SSD。无 fallback、无重试 green、未伪造 `FOUR_STEP_OK`。

**P1**：D-01 recipetool 子项已补证（build env 下 --help/create rc=0），devshell 仍 UNVERIFIED → D-01 部分通过；D-02（ide-sdk 子命令不存在）、D-08（test_world 未跑）保留偏离。

**发布**：m1.0/m1.1 tag 不动；**不打 m1.2**（提示词 §6.1 必过项 D-09 未满足，遵循 RV-M1-S7 §2 与提示词 §6.2）；release-m1 不快进；M2 不启动。分支 `feat-m1.2-d09-e2e` 承载全部工件与如实回填（3 次 CI run 基于 HEAD `03e547a`），不合并、不打 tag。

## 8. M1.2 后续本地补证（2026-11-30，非 CI，口径不变）

> 预热镜像本地 32c/128G 真跑，证据 `artifacts/m1/`。以下均为**本地证据**，不改变 §1 的 D 组结论与 M1 出口句（D-09 判据是 CI 3/3）。

- **四步链路可用**：`four-step.sh --ci` 真跑四步全绿 `FOUR_STEP_OK steps=1,2,3,4`（Step1 build 87s sstate 全命中 / Step2 `YP_DEMO_BUILD_OK` / Step3 `DEPLOY_OK` / Step4 `GDB_BREAKPOINT_HIT`），见 ISS-M1-004、`artifacts/m1/local-four-step-r3/`。过程中定位并修复两处 workflow 代码缺陷（镜像名缺 `.rootfs.`、chown 缺失），此前被 GHCR 403 掩盖。
- **D-07 bblock**：`bblock m4` 生成 22 条 `m4:*` 锁定签名、解锁后清零（`artifacts/m1/d07-d08/bblock-smoke.log`）；P2 可选、不进 gate，结论仍为 P2。
- **D-08 test_world**：`bitbake -S none world` rc=0（2007 recipes 0 errors，写出 signature files，3m23s，`artifacts/m1/d07-d08/test-world.log`）；此前 8G 沙箱 `RESOURCE_PARTIAL` 子项已补证。
- **D-01/D-02/D-09 偏离保留**：devshell/ide-sdk 仍未补证；D-09 仍需 CI 真跑四步 3/3，**不打 m1.2**。

## 9. M1.2 收口：D-09 闭环与发布（2026-11-30）

> 本节覆盖 §7 中"当时未达 3/3、不打 m1.2"的历史记录——授权到位后两卡点已解，D-09 于 2026-11-30 闭环。

**两卡点解除**：

1. **GHCR 403**：包 `yp-distro/m1-prewarm` 是用户级私有包、未关联 repo，仓库级 `GITHUB_TOKEN` 无权读取 → `docker pull` 403。改为 repo secret `GHCR_PAT`（PAT，scopes 含 `read:packages`）登录，Login 步骤 success（见 run 日志）。未改包可见性、未把 token 写入仓库。
2. **18.95G > 14G SSD**：瘦身镜像到 **12.04G**（`IMAGE_UNCOMPRESSED_BYTES=12933133611`）——eSDK sstate-cache 改 symlink 指向 `/work/sstate/dev`（4278 文件 sha256 全同、40 独有合并，devtool 仍 100% sstate 命中）+ 裁掉 git2 中 `linux-yocto.git` 4.1G（Step1 增量路径未读取）。代价：kernel sstate miss 时需联网 git-clone（S7 R7b 如实记录，不改 devtool 判据）。瘦身镜像本地四步仍全绿，推 GHCR digest `sha256:2af79497c290adc3e981e559013e7948e1ca6ecb87e8fee93e375df3742d6f58`。

**连续 3 次真实 CI run（同一 HEAD `f8e07b4`，无重试 green、无 fallback）**：

| run id | event | head_sha | gate | e2e | 四步耗时（hosted 4c/16G，RESOURCE_PARTIAL） |
|---|---|---|---|---|---|
| 46407896191 | push | `f8e07b4` | success | success | Step1 291s / Step2 241s / Step3 13s / Step4 4s |
| 46407906639 | workflow_dispatch | `f8e07b4` | success | success | Step1 284s / Step2 301s / Step3 13s / Step4 3s |
| 46410225982 | workflow_dispatch | `f8e07b4` | success | success | Step1 338s / Step2 395s / Step3 17s / Step4 4s |

三次 run 日志均实证：`PREWARM_IMAGE_BYTES=9661460343`（镜像拉取成功）、四步 `STEP_{1,2,3,4}_END rc=0`、结尾 `FOUR_STEP_OK steps=1,2,3,4`（workdir=/work/e2e）。证据：`gh run view <id> --log`。

**D 组最终结论**：D-03/04/05/06/09 通过；D-01/02/08 部分通过（保留偏离，见 deviations）；D-07 P2 不阻断。M1 出口句"四步流程在 CI 稳定通过"达成（D-09 闭环）。**D-01/02/08 仍部分通过，按提示词 §6.2 不写"M1 全 P1 通过"。**

**发布（见 §3）**：按提示词 §6.2 打 `m1.2` annotated tag、`release-m1` 快进；`m1.0`/`m1.1` 不动；M2 不启动（只能从 m1.2 拉且需人类确认剩余偏离）。

## 10. M1.3 剩余 P1 收口（2026-12-01）

> 本节基于 RV-M1-AUDIT-002 的 F1–F6 与提示词 YP-M1-AI-003。覆盖 §9 的 m1.2 发布状态，推进剩余 P1 到最终结论并打 m1.3。

**F1–F5 文档漂移（只改口径、不改 S0–S7 原始证据）**：
- acceptance §4 "CI hosted 全冷构建"行、§6 出口句均加"m1.1 当时 / v1.3 §9 已覆盖为达成"限定（见 §4/§6 行内注）。
- traceability D-01 补 recipetool+devshell 补证、D-08 补 test_world 本地补证（非 CI）；D-09 已通过不动。
- deviations 加"偏离项当前状态权威表"：DEV-M1-003/004=Closed(m1.2)、DEV-M1-001=Partially Closed（recipetool 已补证、devshell 本轮补）、DEV-M1-002=Open/Partially。
- plan §6 目标标签 m1.0→m1.3、M2 从 m1.3 拉（需人类确认偏离）；workflow 头注释 18.95G→12.04G slimmed/digest pinned。

**D-01 devshell / python devshell → 通过**：本 pin eSDK `devtool` 无 `devshell`/`python` 子命令（`--help` invalid choice）；真实入口是 bitbake `devshell.bbclass` 的 `bitbake -c devshell m4`（`DEVSHELL="bash"` → `exec pseudo bash`，recipe 源码目录 + 完整 devshell 环境）。因容器无终端模拟器，用 `OE_TERMINAL=custom` 生成 `run.do_terminal`，再以 python3 pexpect 在**真 pty** 驱动该 devshell shell：真实 shell 提示（非 `not a tty`）、`pwd`=DEVSHELL_STARTDIR、`DEVSHELL_PTY_OK`、`python3 /tmp/mark.py`→`PY_DEVSHELL_OK`、rc=0。证据 `docs/m1/evidence/devshell-pty-20261201.txt`。非"本地人工打开过"，非交互、可复现。

**D-02 ide-sdk → 部分通过（保留 DEV-M1-002）**：根因确凿——`ide_sdk.py` 存在于 eSDK（非裁剪、非 PYTHONPATH），但本 pin 上游 `ide_sdk.py::register_commands()` 首行 `if context.fixed_setup: return`，eSDK installer 下故意不注册（注释：bootstrapping 在 eSDK 未实现）。`devtool ide-sdk --help` rc=2 `invalid choice`（`IDE_SDK_UNAVAILABLE`）。按提示词 §3.2 情形3 保留偏离，不 hack 包装器、不把 `devtool add/modify/build` 写成 ide-sdk 通过。证据 `docs/m1/evidence/ide-sdk-20261201.txt`。

**D-08 check-layer → 通过（判据解释，不暗改）**：判据按 S4 设计 DES-005 §2.2 = yocto-check-layer 核心用例正向 + 临时坏层负向 FAIL；`test_world` 是 check-layer 内部重用例、非 D-08 必过项（PRD 原文本次 WebFetch 仅返回开头、未抓到 D 组表，判据以 DES-005 记录为准）。核心证据 `CHECK_LAYER_OK positive=PASS negative=PASS`（RV-M1-S4 §3.2）已满足；`test_world` 附加：M1.2 本地 32c/128G `bitbake -S none world` rc=0、2007 recipes/0 errors，非 CI、不作 CI 证据。

**镜像 digest pin（F6）**：workflow `e2e` job 加 `env.PREWARM_IMAGE=ghcr.io/zeek-zhao/yp-distro/m1-prewarm@sha256:2af79497c290adc3e981e559013e7948e1ca6ecb87e8fee93e375df3742d6f58`（已验证 manifest 仍存在、与 m1.2 当前 manifest 一致）；pull/inspect/create 全部改用 `$PREWARM_IMAGE`，不再用可变 `:m1.2` tag。pin 后 CI E2E 复验 run id：`46610117730`（headSha `35247dd`，gate+e2e 全 success；日志实证 `PREWARM_IMAGE ...@sha256:2af79497...` 拉取、四步 Step1 313s/Step2 323s/Step3 16s/Step4 4s 全 rc=0、`FOUR_STEP_OK steps=1,2,3,4` 来自 CI）。按提示词 §5，1 次绿即可（不改 D-09 判据、不重做 3/3）。

**D 组最终结论**：D-01/03/04/05/06/08/09 通过；**D-02 部分通过（ide-sdk 本 pin 上游 eSDK 不提供，DEV-M1-002 保留）**；D-07 P2 不阻断。M1 出口句"四步流程在 CI 稳定通过"达成。**因 D-02 仍偏离，不写"M1 全 P1 通过"。**

**发布（见 §3）**：打 `m1.3` annotated tag（message 写明 D-02 仍偏离）、`release-m1` 快进；`m1.0`/`m1.1`/`m1.2` 不动；M2 从 m1.3 拉，本轮不启动、不写 M2 代码。

## 11. M1.4 D-08 进 CI 与 D-02 决策（2026-12-01）

> 本节基于 RV-M1-AUDIT-003 与提示词 YP-M1-AI-004。修正 D-08 判据（补「进 CI」）、把 `yocto-check-layer` 真正接入 CI（正向门禁 + 坏层负向控制），并按人类决定处理 D-02。

**S9.0 判据修正（不改历史 tag）**：
- `plan` §5 D-08 判据补「`m1-dev.yml` 必须有 `check-layer` job 真实执行正/负向，job 非 0 时 CI 失败并输出失败用例/位置」，并标 M1.3 按旧判据、M1.4 重判。
- 本文档 §1 D-08 结论保留 M1.3「按旧 plan 判据通过」原文，旁注 PRD 要求 CI、M1.4 重判（§11）；不删历史、不冒充 M1.3 已满足 PRD。
- `traceability` D-08 行保留本地证据、补 M1.4 CI run id（见下）。
- `m1.3` tag message 不改；更正仅在本文档与 M1.4 记录。

**S9.1 CI 实现**：
- 新增 `scripts/ci/check-layer-ci.sh`（wrapper，不改 `check-layer.sh` 既有正/负向语义）：正向对 `meta-yp-distro` 断言核心用例全绿，负向控制复制真实层、删 `README` 后断言被拒绝；两者同时成立才输出 `CHECK_LAYER_CI_OK positive=PASS|PARTIAL negative_control=REJECTED`（rc=0），否则输出 `CHECK_LAYER_CI_FAIL` + 失败用例/位置（rc=1）。日志落 `/work/e2e/check-layer-{positive,negative}.log`。
- 修复 `check-layer.sh` 两处日志解析 bug：wrynose 的 yocto-check-layer 用例结果分两行（`INFO: test_x (...)` + `INFO:  ... ok`），原单行 grep 导致 `core_ok=0`；改用 `case_result()` 解析状态字，保留原注释声明的 6/7 `PARTIAL` 判据，不放宽。`test_signatures` 的 `bitbake -S lockedsigs world` 在受限资源下超时，按既有 `RESOURCE_PARTIAL` 口径记 `PARTIAL`（不冒充全绿、不判失败）。
- `.github/workflows/m1-dev.yml` 新增 `check-layer` job（`needs: gate`，hosted `ubuntu-latest`，digest pin 镜像 + `GHCR_PAT` + `git archive` 复制 + always 上传日志）；`workflow_dispatch` 增加 `negative_control` 布尔输入，仅在 dispatch run 容器内删 `README` 注入坏层，不污染仓库。
- 本地预验证（非 CI，不冒充）：容器内正向 `CHECK_LAYER_CI_OK positive=PARTIAL negative_control=REJECTED` rc=0；删 `README` 负向注入 `CHECK_LAYER_CI_FAIL ... fail_cases=[test_readme]` rc=1。

**S9.1 CI 实证（hosted runner，权威证据）**：

| run | event | sha | gate | check-layer | e2e | 关键日志 |
|---|---|---|---|---|---|---|
| `46668456062` | push | `24dcac3` | success | **success** | success | check-layer job `142716854030`：`PREWARM_IMAGE_BYTES=9661460343`（digest pin 拉取）；`CHECK_LAYER_OK positive=PARTIAL negative=PASS`、`core_ok=7/7`；`CHECK_LAYER_CI_NEGATIVE negative_control=REJECTED reason=[test_readme FAIL (README removed)]`；**`CHECK_LAYER_CI_OK positive=PARTIAL negative_control=REJECTED`** |
| `46668524068` | `workflow_dispatch negative_control=true` | `24dcac3` | success | **failure（预期）** | success | check-layer job `142717117020`：`NEGATIVE_CONTROL_INJECTED removed=meta-yp-distro/README`；`CASE test_readme -> FAIL`、`CORE_FAIL case=test_readme`；**`CHECK_LAYER_CI_FAIL positive check failed rc=1 core_ok=6/7 fail_cases=[test_readme]`**——job 失败并指出用例/位置，满足 PRD「层引入不合规写法时 CI 失败并指出位置」；此 fail 是预期负向证据，不冒充 green |

**S9.2 D-02 决策（人类，2026-12-01）**：用户明确选择 **B（继续修 / 换 pin）**。根因依旧：`ide_sdk.py` 存在，但本 pin 上游 `register_commands()` 首行 `if context.fixed_setup: return`，eSDK installer 下故意不注册 `ide-sdk`，`--help` rc=2（`IDE_SDK_UNAVAILABLE`）。按 YP-M1-AI-004 §3「选 B 先开设计评审，不直接改」，本轮**不 hack 包装器、不换 pin、不写实现**，另开 D-02 B 路径设计评审（`docs/m1/reviews/DES-D02-ide-sdk-pin.md`）。

**B1 只读预研（2026-12-01，人类随后指定）**：只读拉取上游 scarthgap/styhead/wrynose/master 四分支的 `ide_sdk.py`，`register_commands()` **全部保留** `if context.fixed_setup: return`（注释逐字一致："This would be possible. But it is not implemented."），master 活跃维护至 2026-10-05 仍未移除，GitHub 无移除该限制的 issue。**结论：换任何现有 pin 都不能让 eSDK 下注册 ide-sdk，B1 出局**（证据见 `DES-D02-ide-sdk-pin.md` §8）。B 路径只剩 B2（非 fixed-setup SDK 形态，需人类裁定是否接受口径变更）；若 B2 也不批，D-02 只能回到 A（接受偏离）。D-02 仍为部分通过，`DEV-M1-002` 保留；不打 m1.4、不启 M2。

**D 组结论（M1.4）**：D-01/03/04/05/06/08/09 通过（D-08 按 PRD 进 CI 实证通过）；D-02 部分通过（人类选 B，待设计评审与后续 pin 验证）；D-07 P2 不阻断。**不写「M1 全 P1 通过」。**

**发布口径（按 YP-M1-AI-004 §4）**：D-02 未取得最终结论（既不通过、也非「人类接受偏离」，而是继续修），**不打 `m1.4` tag**、`release-m1` 停在 `m1.3`（`f960e8c`）、`m1.0`~`m1.3` 全不动、**不启动 M2**。代码改动已落在 `feat-m1.4-d08-ci`（`24dcac3`），待 D-02 B 路径有结论后再决定发布。

> 注：以上 §11 的“D-02 选 B、待 B 路径结论、暂不打 m1.4”为 2026-12-01 中间状态；2026-12-02 人类改选 A，最终口径以 §12 为准。

## 12. M1.4 最终决策：D-02 选 A（接受偏离）并收口（2026-12-02）

> 本节覆盖 §11 末尾“待 B 路径结论”的临时口径。人类在 B1 出局、B2 需改 PRD 口径后，明确改选 **A：接受偏离**。

**决策**：D-02 的 `devtool ide-sdk` 子项按本 pin 上游 `fixed_setup` 限制**接受为已批准偏离**，不再换 pin、不做 B2 的“build 环境替代”、不打上游私有补丁。`DEV-M1-002` 关闭（Closed by accepted deviation），D-02 结论仍为**部分通过**，不得写成通过。

**批准与范围**：

- 批准人：zeek.zhao；日期：2026-12-02。
- 接受内容：本 pin 的 eSDK installer 下 `devtool ide-sdk` 不注册（`ide_sdk.py::register_commands()` 的 `if context.fixed_setup: return`），`--help` rc=2；D-02 的 eSDK 产出、安装、宿主机 cross 编译、部署仍按已验证据成立。
- 不接受：伪造 `ide-sdk` 可用、hack 包装器、把 `devtool add/modify/build` 冒充 `ide-sdk`、改历史 tag。
- 复核条件：若上游未来移除 `fixed_setup` 守卫，或项目换到支持该子命令的 SDK 形态，补 `devtool ide-sdk --help` rc=0 + 一次最小 IDE 集成证据后再升级 D-02。

**M1.4 发布口径（A 路径）**：

- 打 `m1.4` annotated tag，message 必须写：`D-08 check-layer CI green (46668456062; negative-control 46668524068 expected fail)`；`D-02 accepted deviation A (DEV-M1-002 closed; ide-sdk unavailable in this pin's eSDK)`；`NOT all P1 passed`。
- `release-m1` 快进到 `m1.4`，不 force；`m1.0`~`m1.3` 全不动。
- M2 从 `m1.4` 拉，先写 `docs/m2/plan.md`，不直接写内核代码。

**D 组结论（M1.4 final）**：D-01/03/04/05/06/08/09 通过；D-02 部分通过（A 接受偏离）；D-07 P2 不阻断。M1 以 **1 项已接受偏离** 收口，不写“全 P1 通过”。
