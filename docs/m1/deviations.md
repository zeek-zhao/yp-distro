# M1 偏离记录

> PRD D 组验收中，因工具链/资源现实无法完全满足字面判据的项，逐条记录：偏离什么、为什么、实际证据与判据、影响、批准人、复核条件。审计 RV-M1-AUDIT-001 发现的三项口径缺口在此登记，配合 `m1.1` 更正版 acceptance。

| # | 偏离内容 | 理由 | 实际证据与判据 | 影响 | 批准人 | 复核条件 |
|---|---|---|---|---|---|---|
| DEV-M1-001 | D-01 的 `recipetool` 子项未取证：eSDK 内 `recipetool --help`/`create` 均退出 1（`ERROR: This script can only be run after initialising the build environment`） | `recipetool` 依赖 tinfoil/bitbake build env（oe-core `scripts/recipetool` L36 显式校验 `BBPATH`），而 eSDK 上下文未初始化 build env，`esdk-tools/recipetool` 包装器不满足其前置 | 实测退出 1（非可用）；宿主 `quilt --version`=0.69 rc=0、`devtool add/modify/build`（S2 `DEVTOOL_SMOKE_OK`）、目标镜像工具（S1）属实；devshell/python devshell 交互式，plan §M1-S2 明确 CI 不跑 → UNVERIFIED | D-01 由"通过"改判"部分通过"；recipetool/devshell 子项 UNVERIFIED | zeek.zhao（依审计 RV-M1-AUDIT-001 §4，2026-11-28） | 若后续需在 build 环境（oe-init-build-env）内验证 `recipetool create`，或补 devshell 伪终端批处理证据，可重新取证并升级 |
| DEV-M1-002 | D-02 的 `devtool ide-sdk` 子项本 pin `IDE_SDK_UNAVAILABLE`（RV-M1-S2 §3.4 记录 `--help` 退出非 0） | 本 pin 该子命令 `--help` 退出非 0；plan §M1-S2 明示 IDE 全链路不在本轮，仅做可用性检查 | 实测 `IDE_SDK_UNAVAILABLE`（非阻断）；eSDK 构建/安装/cross 编译、`devtool add/modify/build` 属实 | D-02 由"通过"改判"部分通过"；ide-sdk 子项 UNVERIFIED | zeek.zhao（依审计 RV-M1-AUDIT-001 §5，2026-11-28） | 若后续 pin 版本升级使 `ide-sdk --help` 可用，补可用性证据后可升级；IDE 全链路仍不在本轮范围 |
| DEV-M1-003 | D-09 四步流程 CI 未真正执行四步 E2E：`m1-dev.yml` 的 `build-dev`/`four-step-evidence` job 只 echo 本地证据 + 语法校验，无 bitbake/deploy/gdbserver | hosted `ubuntu-latest` 无预热缓存镜像（GHCR `m1-build:latest` 匿名 token 无法获取 manifest = 不存在或私有），plan §3.4 禁止 hosted 全冷构建且不引入 self-hosted → runner 上无法真跑四步；审计 §8 明示"若 hosted 无法跑，D-09 保持未通过，不造假" | workflow 3/3 green 属实（gate 静态门禁 + 资源打印 + 语法校验）；`FOUR_STEP_OK`/`DEPLOY_OK`/`GDB_BREAKPOINT_HIT` 均为本地证据，与 CI 分列；CI 未跑任何一步 E2E | D-09 由"通过"改判"部分通过（仅 CI 框架）"；M1 出口句"四步流程在 CI 稳定通过"未达成；`m1.0` tag message 的 "four-step CI 3/3 green" 为过度结论，由 `m1.1` acceptance 更正，tag 不动 | zeek.zhao（依审计 RV-M1-AUDIT-001 §2/§8，2026-11-28） | 若后续提供可用预热缓存镜像（GHCR 发布含 sstate 的 m1 构建镜像）或获准 self-hosted 32c/128G runner，可按 plan §3.4 在 CI 真跑四步 E2E 并重做 3/3，届时 D-09 可升级；在此之前不得用框架 green 冒充 E2E |
| DEV-M1-004 | M1.2 已产出预热镜像 + 真四步 workflow，但 D-09 仍未达 CI 3/3 E2E：3 次真实 run 的 e2e 全在拉镜像阶段失败 | hosted `ubuntu-latest`=4c/16G/14G SSD；预热镜像 18.95G > 14G SSD；GHCR 包 `yp-distro/m1-prewarm` 为 private 且 `GITHUB_TOKEN`（packages:read）无权读取 → `docker pull` 403。为让 devtool 真跑，eSDK 必须保持原路径 + sstate-cache（relocate 致 sstate 0% 命中、tmp/work 非必需），镜像无法压到 14G 以下——这是提示词 §2.2 磁盘红线与 §3 Step2 完整 devtool 的内在矛盾，非实现缺陷 | 3 次真实 run（`46386622191` push / `46386637785`+`46386642534` dispatch，同一 HEAD `03e547a`）gate 全 success、e2e 全 failure（Pull prewarmed image，403）；`FOUR_STEP_OK` 未来自 CI；无 fallback、无重试 green、未伪造（RV-M1-S7 v1.1 §3） | D-09 保持"部分通过"；M1 出口句仍未达成；按设计 §2/提示词 §6.1 **不打 m1.2、release-m1 不动、M2 不启动** | zeek.zhao（依 RV-M1-S7 v1.1 与提示词 YP-M1-AI-002 §6.1，2026-11-30） | 需满足其一再复核：①将预热镜像包设为 public 或与 repo 正确关联使 `GITHUB_TOKEN` 可拉取；②获准 self-hosted 32c/128G runner 容纳 18.95G 镜像；③显著裁剪镜像到 <14G（但会牺牲 devtool build 的 sstate 命中）。满足后在 CI 真跑四步并重做 3/3，届时 D-09 可升级、m1.2 方可打 |

> **m1.1 更正说明（2026-11-28）**：以上三条源自审计 RV-M1-AUDIT-001，配合 `m1.1` 更正版 acceptance 与 four-step.sh/workflow 修复落地。`m1.0`（`7f771a1`）保留为历史 tag 不动，`release-m1` 仅快进到 `m1.1`；本记录不改写 S0–S5 原始证据与结论，只追加更正。D-07 bblock 仍为 P2/UNVERIFIED 不阻断 M1。

> **M1.2 实测说明（2026-11-30）**：DEV-M1-001 的 `recipetool` 子项已在 build env 下补证成功（`--help`/`create` rc=0），根因确认为"eSDK 裸 shell 未初始化 build env"，但 devshell 仍 UNVERIFIED，D-01 整体仍部分通过。DEV-M1-002（ide-sdk 子命令本 pin 不存在）、DEV-M1-004（D-09 hosted 资源+权限不可行）为新增/延续偏离，均如实保留。DEV-M1-004 明确：不打 m1.2、release-m1 停在 m1.1、M2 不启动；分支 `feat-m1.2-d09-e2e` 承载全部工件与如实回填（3 次 CI run 基于 HEAD `03e547a`），不合并、不打 tag。

> **M1.2 后续补证（2026-11-30，本地 32c/128G 预热镜像，非 CI）**：① D-07 bblock：在完整 build env 下 `bblock m4` 生成 lockfile 含 22 条 `m4:*` 锁定签名、`bblock -r m4` 解锁后清零（`artifacts/m1/d07-d08/bblock-smoke.log`）——此前 8G 沙箱 `P2_UNVERIFIED` 的核心能力已补证；D-07 为 P2 可选、不阻断 M1，结论仍按不进 gate 口径。② D-08 `test_world`：`bitbake -S none world` 在 32c/128G 下 3m23s rc=0，2007 recipes 解析 0 errors、写出 task signature files（`artifacts/m1/d07-d08/test-world.log`）——此前 8G 沙箱卡住的 `RESOURCE_PARTIAL` 子项已补证。③ 上述均为本地证据，不改变 D 组 CI 判据与 M1 出口结论；D-01/02（devshell/ide-sdk）、D-09（CI 3/3）偏离保留。本地真跑四步全绿见 ISS-M1-004（`FOUR_STEP_OK steps=1,2,3,4`，仍非 CI 证据）。

> **M1.2 D-09 闭环说明（2026-11-30，覆盖 DEV-M1-003/004）**：授权到位后解除两卡点——GHCR 私有包 403 用 repo secret `GHCR_PAT`（PAT `read:packages`）登录解决；18.95G>14G 用瘦身镜像 12.04G（eSDK sstate symlink 去重 + 裁 linux-yocto.git 4.1G，devtool 仍 100% 命中）解决，并修 workflow 两处被 403 掩盖的代码 bug（ISS-M1-004 R5/R6）。连续 3 次真实 CI run（`46407896191`/`46407906639`/`46410225982`，同一 HEAD `f8e07b4`）gate+e2e 全 green、四步真跑、`FOUR_STEP_OK steps=1,2,3,4` 来自 CI 日志。**D-09 升为通过，DEV-M1-003/004 闭环**；按提示词 §6.2 打 m1.2、release-m1 快进。D-01（devshell）、D-02（ide-sdk 本 pin 不存在）仍保留偏离；D-08 test_world 已本地补证但整项仍记部分通过。瘦身代价（kernel sstate miss 需联网 git-clone）见 S7 R7b，如实保留。

> **偏离项当前状态权威表（M1.3，2026-12-01；上表为创建时历史条件，不改写）**：
>
> | 偏离 | 当前状态 | 依据 |
> |---|---|---|
> | DEV-M1-001 | **Closed（m1.3）**：`recipetool` 子项已补证（M1.2 build env `--help`/`create` rc=0），devshell/python devshell 子项 M1.3 真 pty 补证通过（`DEVSHELL_PTY_OK`/`PY_DEVSHELL_OK`/rc=0） | 本文件 M1.2 说明；traceability D-01；evidence/devshell-pty-20261201.txt；acceptance §10 |
> | DEV-M1-002 | **Open / Partially（保留；M1.4 人类 2026-12-01 选 B「继续修/换 pin」，非接受偏离）**：根因确凿——`ide_sdk.py` 在 eSDK 存在，但本 pin 上游 `register_commands()` `if context.fixed_setup: return` 使 eSDK 下故意不注册（bootstrapping 未实现）；`--help` rc=2。按 YP-M1-AI-004 §3 选 B：先开设计评审、不直接改、不打 m1.4、不启 M2 | M1.3 §3 根因调查与 evidence/ide-sdk-20261201.txt；acceptance §10/§11；设计评审 `reviews/DES-D02-ide-sdk-pin.md` |
> | DEV-M1-003 | **Closed（m1.2）** | D-09 连续 3 次 CI green、四步真跑；RV-M1-S7 §3.3b、acceptance §9 |
> | DEV-M1-004 | **Closed（m1.2）** | GHCR_PAT + 12.04G 瘦身镜像解决 403/14G；RV-M1-S7 §3.3b、acceptance §9 |
>
> 历史条件行（上表）保留作为偏离来源证据；本状态表为当前结论，未来 AI 不得据历史行重复做 D-09。
