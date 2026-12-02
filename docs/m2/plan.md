# M2 立项计划：内核与驱动开发者平台

| 项 | 值 |
|---|---|
| 文档编号 | YP-M2-PLAN-001 |
| 版本 | v0.2（立项计划 + M2.0 五项决策记录；仅文档，不含内核代码） |
| 基线 | `m1.4`（commit `c95257e`）；M2 代码分支从 `m1.4` 拉 `feat-m2-*`，本轮不创建 |
| 来源 | PRD《yp-wrynose 发行版产品需求文档 v0.1》K 组；链接 `https://my.feishu.cn/docx/PA8kdIhZsoziwvxq3GVcNiVT6mh` |
| 状态 | M2.0 决策已记录（2026-12-02，人类拍板 5 项；仍只交付计划、不写内核代码、不改 M1 tag、不建 M2 代码分支） |
| 责任人 | zeek.zhao |

## 0. 需求原文来源与可信度声明（重要）

本计划的 K-01~K-09 **条目编号与条目标题**来自本仓库内人类编写的项目 prompt 文档逐条转录：

- `docs/ai/m1.3-close-p1-prompt.md` §7：`K-01 三层 fragment、K-02 metadata、K-03 dev-kernel、K-04 目标机编译模块、K-05 模块模板、K-06 签名 P2、K-07 devtool 改内核、K-08 配置差异 P2、K-09 内核冒烟`
- `docs/ai/m1.4-d08-ci-prompt.md` §5：`K-01 三层 fragment、K-02 metadata 目录规范、K-03 dev-kernel edition、K-04 目标机编译模块、K-05 module recipe 模板、K-06 模块签名 P2、K-07 devtool 改内核、K-08 配置差异 P2、K-09 内核冒烟`
- 本轮 `docs/ai/m1.4-close-m2-plan-prompt.md` §3.2 的 Stage 拆分（M2.0~M2.5）给出 K 组到 Stage 的建议归属。

**PRD 正文访问受限（诚实记录）**：本轮用 WebFetch 读取飞书 PRD 仅返回开头「本轮结论 / 背景与问题」三节，**未取得 K 组正文**；直接抓页面为 SPA 空壳，飞书 API 返回 `{"code":5,"msg":"Login Required"}`；无头 Chromium 渲染（`--virtual-time-budget=20000`）仍停在 §3 登录墙前，DOM 只有「本轮结论 / 背景 / 产品定位开头」，无 K-01~K-09。共尝试 **WebFetch×2、curl、飞书 API、无头 Chromium 四种方式均失败**。因此下表「需求原文」列填的是**仓库 prompt 转录的条目标题**，不是 PRD 逐字原文；完整验收判据原文标 `UNVERIFIED（PRD K 组正文未取到）`，待有权限的人提供。本计划不凭记忆编造 K 编号或判据原文，不把转录标题冒充 PRD 原文。（人类 2026-12-02 决策①：据此执行，K 编号/标题以仓库 prompt 转录为准，逐字原文保持 `UNVERIFIED`。）

## 1. 范围

- M2 只做**内核与驱动开发者平台**：kernel fragment 规范、metadata 目录规范、dev-kernel edition、目标机模块编译、模块 recipe 模板、devtool 改内核、配置差异、模块签名、内核冒烟与 CI 门禁。
- **不重做 M1 的 eSDK / 部署 / 调试链路**；M1 的 D 组证据链继续有效，M2 不回归、不改写 M1 tag。
- M2 从 `m1.4` 拉 `feat-m2-*` 分支；本轮只在 `feat-m1.4-d08-ci` 交付本计划文档，**不建 M2 代码分支、不改 `kas/`、不写 `.bbappend`、不写 module 模板、不写内核代码**。
- 全链路仍走 **kas 单一入口**（PRD 决策项：bitbake-setup 不启用、local.conf 不手工改）。

## 2. 需求映射表（K-01~K-09）

> 「需求原文」列为仓库 prompt 转录标题（见 §0）；「验收判据」列为**计划建议判据**，非 PRD 原文（保持 `UNVERIFIED`）。证据形式均为计划产出物，本轮尚未产生。以下括号中的「决策②③④⑤」为 2026-12-02 人类已拍板项，已落入对应判据。

| 编号 | 需求原文（仓库 prompt 转录） | 建议验收判据（可执行/可复现/有日志标记） | 计划 Stage | 证据形式 | 优先级 |
|---|---|---|---|---|---|
| K-01 | 三层 fragment | **决策②（Yocto 官方定义）**：三层采用 yocto-kernel-cache 的 `cfg/`（通用配置层）+ `features/`（功能层）+ `bsp/`（板级层），经 `KERNEL_FEATURES` / `KERNEL_CONFIG_FRAGMENTS` 叠加（依据 `docs.yoctoproject.org/kernel-dev/advanced.html` §3「Working with Advanced Metadata」）。`cfg/`+`features/`+`bsp/` 各有真实 `.cfg`/`.scc`；两次 `kas dump` 叠加同一组 fragment 结果 diff 为空 → `FRAGMENT_STACK_STABLE`；配置经 `kernel_configcheck` 无 `unmet` → `FRAGMENT_CONFIG_OK`；叠加顺序文档化 | M2.1 | `kas` dump 输出 + diff 日志 + kernel configcheck 日志 | P1 |
| K-02 | metadata 目录规范（metadata 目录规范） | kernel metadata 目录有明确 schema（fragment 命名、layer 挂点、`KERNEL_CONFIG_FRAGMENTS` 入口）；`yocto-check-layer` 对新增 kernel metadata 目录正向通过 → `KERNEL_METADATA_CHECK_LAYER_OK`；目录规范写入文档且可被脚本校验 → `METADATA_SCHEMA_OK` | M2.1 | 目录规范文档 + check-layer 正向日志 + 校验脚本输出 | P1 |
| K-03 | dev-kernel edition | `kas/editions/dev-kernel.yml` 从占位升级为真实 target / image / kernel recipe 挂点；`kas dump kas/yp.yml:editions/dev-kernel.yml` 可解析且两次 diff 空 → `DEV_KERNEL_EDITION_OK`；`bitbake <dev-kernel-image>` 构建 rc=0 且产出含 kernel headers + 工具链 → `DEV_KERNEL_IMAGE_OK` | M2.2 | kas dump/diff 日志 + bitbake 构建日志 + 镜像清单 | P1 |
| K-04 | 目标机编译模块 | **决策③**：目标机沿用 `qemux86-64`（M1 已验证，不引入真实 BSP）。在该目标机上按文档步骤交叉编译一个示例外模块并 `.ko` 产出，目标机 `insmod`/`rmmod` 成功 → `TARGET_MODULE_LOAD_OK`；负向（错误符号/错架构）失败并指出原因 → `TARGET_MODULE_NEG_OK` | M2.2 | 模块编译 + 目标机加载日志、`.ko` 产物路径 | P1 |
| K-05 | module recipe 模板（module recipe 模板） | 提供可复制的 module recipe 模板（含 `SRC_URI`、`inherit module`、`S`/`B`、依赖 kernel headers）；用模板从零生成一个新模块 recipe 并构建 rc=0 → `MODULE_TEMPLATE_BUILD_OK`；模板有 README 说明接入 dev-kernel edition 的步骤 | M2.2 | 模板文件 + README + 生成 recipe 的构建日志 | P1 |
| K-06 | 模块签名（P2） | 模块签名密钥生成与托管流程文档化（密钥不入库）；开启签名后目标机 `modinfo` 可见签名且未签名模块被拒绝 → `MODULE_SIGN_OK` + `MODULE_SIGN_NEG_OK`；密钥泄露路径与轮换流程写明 | M2.4 | 签名配置 + modinfo 日志 + 负向拒绝日志 + 密钥管理文档 | P2（不阻断） |
| K-07 | devtool 改内核 | **决策④**：内核 recipe 用 `linux-yocto`（不自建独立 recipe），bbappend/fragment 挂点围绕 linux-yocto 设计。用 `devtool modify linux-yocto` 拿到可编辑源码树，改动一个 fragment/配置项后重新构建并经 configcheck → `DEVTOOL_KERNEL_MODIFY_OK`；改动可回退、工作树干净 → `DEVTOOL_KERNEL_CLEAN_OK` | M2.3 | devtool 命令序列日志 + diff + 重建/configcheck 日志 | P1 |
| K-08 | 配置差异（P2） | 给出 dev-kernel 与 prod 内核 `.config` 差异报告（逐项 diff + 来源说明）；差异项可追溯到具体 fragment → `CONFIG_DIFF_TRACE_OK`；prod 无调试/签名豁免项残留的负向检查 → `CONFIG_DIFF_NEG_OK` | M2.3 | `.config` diff 产物 + 追溯表 + 负向日志 | P2（不阻断） |
| K-09 | 内核冒烟 | 在 CI 中跑内核冒烟：目标机启动到 login prompt、内核版本与预期 fragment 生效、`dmesg` 无致命错误 → `KERNEL_SMOKE_OK`；`m1-dev.yml`（或 M2 新 workflow）新增 `kernel-smoke` job，正常 run green、注入坏 fragment 的负向 run 按预期 fail 并指出位置 → `KERNEL_SMOKE_CI_OK` + `KERNEL_SMOKE_CI_NEG_OK` | M2.5 | 目标机启动日志 + CI run id/job 日志 | P1 |

> 判据设计原则：每条都有明确日志标记、可复现命令、产物路径；**不允许"构建成功即通过"**。K-06/K-08 为 P2，不阻断 M2 出口，但需在验收表如实标注通过/不通过，不伪造。

## 3. 现状盘点（只读，不改代码）

盘点时间：2026-12-02；方法：`git ls-files` + `git grep` + 查看文件内容（排除 `sstate/`、`downloads/` 缓存二进制）。**结论用「已存在 / 占位 / 缺失」，不写「已通过」。**

| 项 | 结论 | 依据 |
|---|---|---|
| `kas/editions/dev-kernel.yml` | **占位** | 文件存在，但自注释「独立内核 recipe 覆盖点、menuconfig 片段挂点（占位，无 BSP）」，仅 `DISTRO_FEATURES:append = " debug-tweaks"` 与 `KERNEL_CONFIG_FRAGMENTS ??= ""`；无真实 target/image/kernel recipe 挂点 |
| `linux-yocto` bbappend | **缺失** | `git ls-files` 中无任何 `.bbappend`；仅在 `sstate/` 与 `downloads/` 缓存中有 linux-yocto 6.18.52 构建痕迹（非 layer 源码） |
| kernel metadata 目录 / 三层 fragment | **缺失** | `git ls-files` 无 `recipes-kernel`、`kernel-meta`、`.scc`、`.cfg` 等 fragment 文件；`KERNEL_CONFIG_FRAGMENTS` 仅在 `kas/editions/dev-kernel.yml`、`scripts/check-vars.sh`、`docs/m0/variable-index.md` 中被声明/检查 |
| dev-kernel 镜像 recipe | **缺失** | `meta-yp-distro/recipes-core/images/` 只有 `yp-image-dev.bb`、`yp-image-prod.bb`（M1 D-04），无 dev-kernel 专用 image |
| module recipe 模板 | **缺失** | tracked 文件无 module recipe 模板；`packagegroup-yp-kernel-tools.bb` 是 M1 的目标工具包组（含 trace-cmd 等），非模块模板 |
| kgdb / ftrace 配置 | **缺失** | `git grep` 命中 kgdb/ftrace 仅在 docs（M1 验收/设计文档）与 script 注释，无内核配置/fragment 落地 |
| kselftest | **缺失** | 无 kselftest 相关 recipe、fragment、脚本 |
| 内核 CI 门禁 | **缺失** | `.github/workflows/` 只有 `m0-gate.yml`、`m0.yml`、`m1-dev.yml`；`m1-dev.yml` 的 `check-layer` job 针对 M1 `meta-yp-distro`，非内核冒烟 |
| kas 入口 / edition 叠加机制 | **已存在** | `kas/yp.yml` include `base.yml` + `machines/qemux86-64.yml`；edition 通过命令行叠加（`kas dump kas/yp.yml:editions/dev-kernel.yml`），M0 已实证 `EDITION_OK dev-kernel` |
| 目标机 QEMU machine | **已存在** | `kas/machines/qemux86-64.yml`；M1 已用该 machine 完成部署/调试（`DEPLOY_OK target=root@127.0.0.1 port=2222`） |
| 内核构建缓存 | **已存在（非 layer 源码）** | `sstate/` 有 linux-yocto 6.18.52 的 metadata/checkout/configme/compile_kernelmodules 等 sstate 条目；`downloads/git2/git.yoctoproject.org.linux-yocto.git` 存在。可复用于加速 M2，但不代表 M2 能力已具备 |

**总判断**：M2 的内核/驱动能力目前**全部处于占位或缺失状态**；只有 kas 入口、QEMU machine 与内核构建缓存可复用。M2.1 起需从零建立 fragment/metadata 规范，M2.2 起需把 dev-kernel edition 从占位升级为真实配置。

## 4. Stage 拆分（建议，M2.0 评审可调整）

| Stage | 内容 | 覆盖 K | 依赖 |
|---|---|---|---|
| **M2.0** 需求/基线/风险评审（只文档） | 补全 PRD K 组原文与判据（§0 的 `UNVERIFIED` 项）；确认三层 fragment 定义、目标机形态、签名密钥方案；更新本计划为 v0.2 | 全部（评审） | `m1.4` |
| **M2.1** 三层 kernel fragment + metadata 规范 | 建立三层 fragment 目录与叠加顺序；定义 kernel metadata schema；接 `yocto-check-layer` 正向；`KERNEL_CONFIG_FRAGMENTS` 挂点落地 | K-01、K-02 | M2.0 |
| **M2.2** dev-kernel edition 与目标机模块编译 | dev-kernel.yml 从占位升级为真实 target/image/kernel recipe；dev-kernel image 产出 headers + 工具链；示例模块交叉编译 + 目标机 insmod/rmmod；module recipe 模板 + README | K-03、K-04、K-05 | M2.1 |
| **M2.3** devtool 改内核与配置差异 | `devtool modify` 内核 recipe 改 fragment/配置并重建；dev-kernel vs prod `.config` 差异报告与追溯（K-08 P2） | K-07、K-08(P2) | M2.2 |
| **M2.4** 模块签名（P2） | 密钥生成/托管/轮换文档；签名开启后目标机验签正/负向；密钥不入库 | K-06(P2) | M2.2 |
| **M2.5** 内核冒烟 + CI 门禁 + 验收 | 目标机启动/内核版本/fragment 生效/dmesg 冒烟；新增 CI `kernel-smoke` job（正常 green + 坏 fragment 负向 fail 并指出位置）；汇总验收表 | K-09 | M2.1~M2.4 |

### 每 Stage 出口判据（可执行、可复现、有日志标记）

| Stage | 出口判据（全部满足才可进入下一 Stage） |
|---|---|
| M2.0 | 本计划 v0.2 中 §0 的 `UNVERIFIED` 项全部替换为 PRD 原文或人类书面确认；§5 决策点全部有结论；评审记录落 `docs/m2/reviews/`。**只文档，无代码** |
| M2.1 | `FRAGMENT_STACK_STABLE`（两次 kas dump diff 空）+ `FRAGMENT_CONFIG_OK`（kernel configcheck 无 unmet）+ `KERNEL_METADATA_CHECK_LAYER_OK`（check-layer 正向）+ `METADATA_SCHEMA_OK` |
| M2.2 | `DEV_KERNEL_EDITION_OK`（dump 可解析且 diff 空）+ `DEV_KERNEL_IMAGE_OK`（image rc=0 且含 headers/工具链）+ `TARGET_MODULE_LOAD_OK` + `TARGET_MODULE_NEG_OK` + `MODULE_TEMPLATE_BUILD_OK` |
| M2.3 | `DEVTOOL_KERNEL_MODIFY_OK` + `DEVTOOL_KERNEL_CLEAN_OK`；K-08：`CONFIG_DIFF_TRACE_OK` + `CONFIG_DIFF_NEG_OK`（P2，未达则如实记 P2 未闭环，不阻断） |
| M2.4 | `MODULE_SIGN_OK` + `MODULE_SIGN_NEG_OK` + 密钥管理文档落盘且密钥不在 tracked 文件（P2，未达如实记录） |
| M2.5 | `KERNEL_SMOKE_OK` + `KERNEL_SMOKE_CI_OK` + `KERNEL_SMOKE_CI_NEG_OK`（CI run id 回填）；M2 验收表逐 K 给出通过/部分/未达，P2 不阻断但如实标注 |

> 所有判据必须给出**命令 + 日志标记 + 产物路径**；只有"构建成功"不构成通过。任一项达不到则保留偏离/部分通过记录，不伪造 green。

## 5. 资源口径

- 容器构建**不加** `--cpus` / `--memory` / `--cpu-quota` / `--cpuset-cpus` 限制；机器有多少核/内存就用多少。
- 低于 **32c / 128G** 的环境，实测结果标注 `RESOURCE_PARTIAL`（资源受限口径），不冒充满配结论；在证据中记录实际 `nproc` 与内存。
- **4c / 8G 全冷构建不做**；所有构建基于 M0/M1 已积累的 `sstate/` 与 `downloads/` 缓存（预热镜像 digest pin 机制沿用 M1）。
- hosted runner 使用 M1 既有预热镜像（digest pin + `GHCR_PAT`），内核相关新增 sstate 条目随 M2 迭代增量累积，不重建全量缓存。

## 6. 风险与缓解（每条含"失败时如何诚实记录"）

| 风险 | 缓解 | 失败时如何诚实记录 |
|---|---|---|
| 内核体积/构建时长激增（kernel + modules 全编） | 基于现有 linux-yocto sstate 缓存增量构建；fragment 分三层按需叠加，避免全特性；必要时拆 Stage | 记录实际耗时/产物大小与超时点，标 `RESOURCE_PARTIAL` 或 `TIMEOUT`，不写"构建成功即通过" |
| hosted runner 磁盘不足（内核 build 目录 + sstate 增长） | 沿用 M1 digest pin 瘦身镜像；构建后清理中间 build 目录；sstate 增量提交 | 记录磁盘峰值与 `df` 输出；磁盘满失败标 `DISK_LIMIT`，不删证据掩盖 |
| sstate 命中不稳定（改 fragment 导致大量 miss） | fragment 改动最小化、分层稳定；两次 kas dump diff 断言；缓存分层（dev sstate 独立） | 记录 sstate hit/miss 统计；miss 导致重编标 `SSTATE_MISS`，不作假 green |
| kernel fragment 冲突（多层叠加配置项互相覆盖） | 三层顺序固定并文档化；`kernel_configcheck` 每层校验无 `unmet`；负向注入冲突 fragment 验证被拒 | 记录冲突配置项与 `FRAGMENT_CONFLICT`；冲突未解则该 Stage 不出口，保留偏离 |
| 模块签名密钥管理（密钥泄露/轮换） | 密钥不入库、CI 用 secret 注入；文档化生成/轮换/吊销流程；P2 不阻断 | 密钥方案未定则 K-06 标 `UNVERIFIED (P2)`，不伪造签名证据 |
| QEMU 目标机启动时间（冒烟 job 超时） | 复用 M1 已验证的 qemux86-64 machine；冒烟只验启动到 login + 关键标记，不做全功能测试 | 记录启动耗时与超时点，标 `QEMU_BOOT_TIMEOUT`；CI job 失败如实保留，不冒充 green |
| PRD K 组正文不可访问（§0） | 用仓库 prompt 转录编号/标题先立项；M2.0 由有权限者补全原文 | 在 §0 与需求表标 `UNVERIFIED`；不把转录标题冒充 PRD 原文，不凭记忆编判据 |

## 7. 不做什么（本轮红线）

- 不在 M2.0 写内核代码、fragment、`.bbappend`、module 模板（只文档）。
- 不改 M1 的任何 tag（`m1.0`~`m1.4`）与 `release-m1`；不重做 M1 的 eSDK/部署/调试链路。
- 不创建 `feat-m2-*` 代码分支、不改 `kas/`、不写任何 recipe/配置代码。
- 不引入 self-hosted runner 假设；hosted runner + 预热镜像 + `GHCR_PAT` 沿用 M1 口径。
- 不伪造 CI/tag/日志；未验证写 `UNVERIFIED`；不把本地证据写成 CI 证据。
- 提交身份只用 `zeek.zhao <zeek.zhao@foxmail.com>`，不允许 AI 署名。

## 8. M2.0 决策记录（2026-12-02 人类拍板，已落实）

| # | 决策点 | 人类决定 | 落实位置 |
|---|---|---|---|
| ① | PRD K 组原文 | **抓取网上内容决定**：已用 WebFetch×2 / curl / 飞书 API / 无头 Chromium 四种方式尽力抓取，均受登录墙限制未取到 K 组正文。**K 编号与标题以仓库人类 prompt 转录为准；逐字原文与判据原文保持 `UNVERIFIED`，不编造**；后续有权限时补全 | §0、§2 表头 |
| ② | 三层 fragment 定义 | **按 Yocto 官方定义**：`cfg/`（通用配置）+ `features/`（功能）+ `bsp/`（板级）三层，经 `KERNEL_FEATURES` / `KERNEL_CONFIG_FRAGMENTS` 叠加（依据 Yocto 官方 kernel-dev §3 文档） | §2 K-01、K-02 |
| ③ | 目标机形态 | **沿用 `qemux86-64`**（M1 已验证），不引入真实 BSP | §2 K-04、§3 现状盘点 |
| ④ | 内核 recipe | **用 `linux-yocto`**，不自建独立内核 recipe；bbappend/fragment 挂点围绕 linux-yocto | §2 K-03/K-07、§3 |
| ⑤ | K-06/K-08 P2 口径 | **同意**两者为 P2、不阻断 M2 出口，只如实标注；签名密钥不入库、CI 用 secret 注入，生成/轮换/吊销流程文档化 | §2 K-06/K-08、§6 风险表 |

> 五项决策已拍板并记录，M2.0 出口判据（计划 v0.2 + 决策记录）达成。但本轮仍**只交付计划**：不打 M2 tag、不建 `feat-m2-*` 代码分支、不改 `kas/`、不写内核代码；待人类另行明确"启动 M2 实现"后再进入 M2.1。
