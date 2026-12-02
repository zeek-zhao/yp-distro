# M2 立项计划：内核与驱动开发者平台

| 项 | 值 |
|---|---|
| 文档编号 | YP-M2-PLAN-001 |
| 版本 | v0.3（立项计划 + M2.0 五项决策记录 + **PRD K 组原文回填**；仅文档，不含内核代码） |
| 基线 | `m1.4`（commit `c95257e`）；M2 代码分支从 `m1.4` 拉 `feat-m2-*`，本轮不创建 |
| 来源 | PRD《yp-wrynose 发行版产品需求文档 v0.1》§4.3 K 组；飞书链接 `https://my.feishu.cn/docx/PA8kdIhZsoziwvxq3GVcNiVT6mh`，Markdown 存档 `docs/prd/yp-wrynose-prd-v0.1.md` |
| 状态 | M2.0 决策已记录 + PRD 原文已取到（2026-12-02；经分享链接无头渲染取全 K 组）；仍只交付计划、不写内核代码、不改 M1 tag、不建 M2 代码分支 |
| 责任人 | zeek.zhao |

## 0. 需求原文来源与可信度声明（重要）

**PRD K 组原文已取到（2026-12-02）**：人类提供了飞书分享链接 `https://feishu.doubao.com/docx/PA8kdIhZsoziwvxq3GVcNiVT6mh`。先用 WebFetch×2 / curl / 飞书 API 均受登录墙限制失败，最终用**大窗口无头 Chromium 渲染分享页**（`--window-size=1440,20000 --virtual-time-budget=60000`）触发懒加载，取到含 K-01~K-11 的完整 DOM，按飞书块结构机械转写为 Markdown，存档于 **`docs/prd/yp-wrynose-prd-v0.1.md`**（§4.3 为 K 组）。本计划 §2 的「需求原文」列改为 **PRD 逐字原文**（不再是仓库 prompt 转录），`UNVERIFIED` 已消除。

**与早期转录的三处实质差异（以 PRD 原文为准）**：

1. **K 组共 11 条，不是 9 条**：仓库历史 prompt（m1.3/m1.4 prompt）只列到 K-09，**漏了 K-10「cmdline 契约」与 K-11「内核版本策略」**。本计划按 PRD 补齐 K-01~K-11。
2. **K-01「三层」定义不同**：早期计划按 Yocto 官方假设写成 `cfg/`+`features/`+`bsp/`；**PRD 原文为「发行版基线 / BSP 硬件 / 产品增量」三层，加载顺序固定、后层不得覆盖前层基线项**。决策②据此按 PRD 原文修正（Yocto 的 `cfg/features/bsp` 仅作实现参考，非需求原文）。
3. **K-02 目录规范**：PRD 原文为 `kernel-meta/<bsp>/cfg/*.scc`，ktype 与 feature 组合由发行版维护（早期写成泛化的"metadata schema"）。

## 1. 范围

- M2 只做**内核与驱动开发者平台**（PRD K 组 K-01~K-11 共 11 条）：三层 fragment 契约、metadata 目录规范、dev-kernel edition、目标机模块编译、module recipe 模板、模块签名、devtool 改内核、配置差异工具、内核冒烟、cmdline 契约、内核版本策略。
- **不重做 M1 的 eSDK / 部署 / 调试链路**；M1 的 D 组证据链继续有效，M2 不回归、不改写 M1 tag。
- M2 从 `m1.4` 拉 `feat-m2-*` 分支；本轮只在 `feat-m1.4-d08-ci` 交付本计划文档，**不建 M2 代码分支、不改 `kas/`、不写 `.bbappend`、不写 module 模板、不写内核代码**。
- 全链路仍走 **kas 单一入口**（PRD 决策项：bitbake-setup 不启用、local.conf 不手工改）。

## 2. 需求映射表（K-01~K-11）

> 「需求原文」列与「验收标准」列均为 **PRD §4.3 逐字原文**（见 `docs/prd/yp-wrynose-prd-v0.1.md`，`UNVERIFIED` 已消除）。「计划判据」列是把 PRD 验收标准落到可执行日志标记的**计划细化**，非 PRD 原文。证据形式均为计划产出物，本轮尚未产生。「决策②③④⑤」为 2026-12-02 人类已拍板项，已落入对应判据。

| 编号 | PRD 需求原文（逐字） | PRD 验收标准（逐字） | 计划判据（可执行/可复现/有日志标记） | Stage | 证据形式 | 优先 |
|---|---|---|---|---|---|---|
| K-01 | 三层 fragment 契约：内核配置分发行版基线、BSP 硬件、产品增量三层，加载顺序固定，后层不得覆盖前层基线项。 | 三层同时启用时构建通过；基线项被覆盖时自检报错 | **决策②按 PRD 修正**：三层=发行版基线/BSP 硬件/产品增量（非早期 Yocto `cfg/features/bsp` 假设，后者仅实现参考）。三层 fragment 各有真实 `.cfg`/`.scc`，叠加顺序固定；三层同时启用构建 rc=0 → `FRAGMENT_STACK_OK`；注入覆盖基线项时自检报错 → `FRAGMENT_OVERRIDE_NEG_OK`；两次 `kas dump` diff 空 → `FRAGMENT_STACK_STABLE` | M2.1 | kas dump/diff + 构建日志 + 负向自检日志 | P1 |
| K-02 | 内核 metadata 目录规范：BSP 按 `kernel-meta/<bsp>/cfg/*.scc` 组织；ktype 与 feature 组合由发行版维护。 | 新增一块板子只需按规范放 cfg，无需改发行版代码 | 目录按 `kernel-meta/<bsp>/cfg/*.scc` 落地；新增一个示例 BSP 仅放 cfg 即被 `KERNEL_FEATURES` 纳入、无需改 distro 代码 → `KERNEL_META_BSP_OK`；`yocto-check-layer` 正向通过 → `KERNEL_METADATA_CHECK_LAYER_OK` | M2.1 | 目录树 + 示例 BSP 构建日志 + check-layer 日志 | P1 |
| K-03 | dev-kernel edition：镜像内置内核头文件、交叉工具链、kgdb、ftrace 与动态 debug，支持 QEMU 源码级调试。 | 在 QEMU 上设置内核断点并单步，与源码对应 | `kas/editions/dev-kernel.yml` 从占位升级为真实 target/image/kernel 挂点；image 含 headers+交叉工具链+kgdb+ftrace → `DEV_KERNEL_IMAGE_OK`；**决策③**在 `qemux86-64` 上设内核断点单步、源码行对应 → `QEMU_KERNEL_BREAKPOINT_OK` | M2.2 | kas dump + 镜像包清单 + QEMU gdb 日志 | P1 |
| K-04 | 目标机编译模块：支持在目标机上直接编译树外模块。 | 目标机上一条 make 命令产出并加载模块 | 目标机一条 `make` 产出 `.ko` 并 `insmod` 成功 → `TARGET_MODULE_LOAD_OK`；负向（错符号/错架构）失败并指出原因 → `TARGET_MODULE_NEG_OK` | M2.2 | 目标机 make/insmod 日志 + `.ko` 产物 | P1 |
| K-05 | 模块 recipe 模板：提供继承 module 类的 recipe 模板，覆盖常见驱动形态。 | 新驱动按模板落地，不再从零拼打包逻辑 | 提供 `inherit module` 的 recipe 模板 + README；用模板从零生成一个新驱动 recipe 并构建 rc=0 → `MODULE_TEMPLATE_BUILD_OK` | M2.2 | 模板文件 + README + 生成 recipe 构建日志 | P1 |
| K-06 | 模块签名策略：安全档位强制模块签名，密钥来源与签名流程由发行版规定。 | 未签名模块在安全 edition 上拒绝加载 | **决策⑤**：密钥不入库、CI 用 secret 注入，生成/轮换/吊销流程文档化；安全 edition 上签名模块加载成功、未签名模块被拒 → `MODULE_SIGN_OK` + `MODULE_SIGN_NEG_OK` | M2.4 | 签名配置 + 目标机加载/拒绝日志 + 密钥管理文档 | P2（不阻断） |
| K-07 | devtool 改内核路径保持可用：内核 recipe 固定为 linux-yocto，确保 devtool modify virtual/kernel 不被破坏。 | devtool modify 内核后修改配置与补丁能正常构建 | **决策④**：内核 recipe 固定 `linux-yocto`（与 PRD 原文一致）；`devtool modify virtual/kernel` 后改配置+补丁并重建经 configcheck → `DEVTOOL_KERNEL_MODIFY_OK`；改动可回退、工作树干净 → `DEVTOOL_KERNEL_CLEAN_OK` | M2.3 | devtool 命令序列 + diff + 重建/configcheck 日志 | P1 |
| K-08 | 配置差异工具：提供工具对比两套 fragment 或生成的配置差异。 | 输出可读差异清单，标明新增与移除项 | 提供对比两套 fragment / 生成配置的差异工具，输出含新增/移除项的可读清单 → `CONFIG_DIFF_TRACE_OK` | M2.3 | 差异工具脚本 + 差异清单产物 | P2（不阻断） |
| K-09 | 内核冒烟测试：CI 跑 kselftest 子集与模块加载检查。 | 内核变更提交后自动出冒烟结果，失败阻断合入 | CI `kernel-smoke` job 跑 **kselftest 子集 + 模块加载检查**（按 PRD，非早期假设的 login prompt/dmesg）；正常 run green → `KERNEL_SMOKE_CI_OK`，注入坏 fragment/坏模块的负向 run 按预期 fail 并指出位置 → `KERNEL_SMOKE_CI_NEG_OK` | M2.5 | CI run id/job 日志 + kselftest 结果 | P1 |
| K-10 | cmdline 契约：内核命令行基线由发行版变量统一提供，BSP 只能追加。 | 多块板子命令行基线一致，差异项可枚举 | 发行版变量统一提供 cmdline 基线，BSP 仅追加（`:append`）；多块板子基线一致、差异项可枚举 → `CMDLINE_BASELINE_OK`；BSP 试图覆盖基线时自检报错 → `CMDLINE_OVERRIDE_NEG_OK` | M2.1 | cmdline 配置 + 多板对比日志 + 负向自检 | P1 |
| K-11 | 内核版本策略：跟随基线 LTS 内核，仅接受安全与关键修复，变更出公告。 | 内核变更均有记录与影响说明，可追溯到发布版本 | 内核版本跟随基线 LTS；仅安全/关键修复入库；每次变更有公告与影响说明、可追溯到发布版本 → `KERNEL_VERSION_TRACE_OK` | M2.0/M2.5 | 版本策略文档 + 变更公告 + 追溯表 | P1 |

> 判据设计原则：每条都有明确日志标记、可复现命令、产物路径；**不允许"构建成功即通过"**。K-06/K-08 为 P2（PRD 明确），不阻断 M2 出口，但需在验收表如实标注通过/不通过，不伪造。K-10/K-11 为 PRD 原文新增（早期 prompt 转录遗漏），本轮补齐。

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
| **M2.0** 需求/基线/风险评审（只文档） | PRD K 组原文已取到并回填（§0，`UNVERIFIED` 消除）；五项决策已记录；内核版本策略（K-11）文档化 | 全部（评审） | `m1.4` |
| **M2.1** 三层 kernel fragment + metadata + cmdline 规范 | 三层 fragment（发行版基线/BSP 硬件/产品增量，PRD K-01）与固定叠加顺序；`kernel-meta/<bsp>/cfg/*.scc`（K-02）；cmdline 基线变量与 BSP 追加契约（K-10）；接 `yocto-check-layer` 正向 | K-01、K-02、K-10 | M2.0 |
| **M2.2** dev-kernel edition 与目标机模块编译 | dev-kernel.yml 升级为真实 target/image/kernel；image 含 headers+工具链+kgdb+ftrace+动态 debug（K-03）；QEMU 内核断点单步；示例模块交叉编译 + 目标机 make/insmod/rmmod（K-04）；module recipe 模板（K-05） | K-03、K-04、K-05 | M2.1 |
| **M2.3** devtool 改内核与配置差异 | `devtool modify virtual/kernel`（linux-yocto）改配置+补丁并重建（K-07）；配置差异工具输出新增/移除清单（K-08 P2） | K-07、K-08(P2) | M2.2 |
| **M2.4** 模块签名（P2） | 密钥生成/托管/轮换文档；安全 edition 上验签正/负向；密钥不入库（K-06） | K-06(P2) | M2.2 |
| **M2.5** 内核冒烟 + CI 门禁 + 验收 | CI `kernel-smoke` job 跑 kselftest 子集 + 模块加载检查（K-09，正常 green + 坏 fragment 负向 fail 并指出位置）；内核版本策略/公告追溯（K-11）；汇总验收表 | K-09、K-11 | M2.1~M2.4 |

### 每 Stage 出口判据（可执行、可复现、有日志标记）

| Stage | 出口判据（全部满足才可进入下一 Stage） |
|---|---|
| M2.0 | PRD K 组原文已取到并回填（§0 无 `UNVERIFIED`）；五项决策已记录（§8）；K-11 内核版本策略文档化；评审记录落 `docs/m2/reviews/`。**只文档，无代码** |
| M2.1 | `FRAGMENT_STACK_OK`（三层同时启用构建 rc=0）+ `FRAGMENT_OVERRIDE_NEG_OK`（覆盖基线项自检报错）+ `FRAGMENT_STACK_STABLE`（两次 kas dump diff 空）+ `KERNEL_META_BSP_OK` + `KERNEL_METADATA_CHECK_LAYER_OK` + `CMDLINE_BASELINE_OK` + `CMDLINE_OVERRIDE_NEG_OK` |
| M2.2 | `DEV_KERNEL_IMAGE_OK`（含 headers/工具链/kgdb/ftrace/动态 debug）+ `QEMU_KERNEL_BREAKPOINT_OK`（QEMU 内核断点单步对源码）+ `TARGET_MODULE_LOAD_OK` + `TARGET_MODULE_NEG_OK` + `MODULE_TEMPLATE_BUILD_OK` |
| M2.3 | `DEVTOOL_KERNEL_MODIFY_OK` + `DEVTOOL_KERNEL_CLEAN_OK`；K-08：`CONFIG_DIFF_TRACE_OK`（P2，未达如实记 P2 未闭环，不阻断） |
| M2.4 | `MODULE_SIGN_OK` + `MODULE_SIGN_NEG_OK` + 密钥管理文档落盘且密钥不在 tracked 文件（P2，未达如实记录） |
| M2.5 | `KERNEL_SMOKE_CI_OK` + `KERNEL_SMOKE_CI_NEG_OK`（CI 跑 kselftest 子集+模块加载检查，run id 回填）+ `KERNEL_VERSION_TRACE_OK`（K-11）；M2 验收表逐 K-01~K-11 给出通过/部分/未达，P2 不阻断但如实标注 |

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
| 模块签名密钥管理（密钥泄露/轮换） | 决策⑤：密钥不入库、CI 用 secret 注入；文档化生成/轮换/吊销流程；P2 不阻断 | 密钥方案未落地则 K-06 标 `P2 未闭环`，不伪造签名证据 |
| QEMU 目标机启动时间（kselftest 冒烟 job 超时） | 复用 M1 已验证的 qemux86-64 machine；冒烟按 PRD K-09 跑 kselftest 子集 + 模块加载检查，不做全功能测试 | 记录启动/测试耗时与超时点，标 `QEMU_BOOT_TIMEOUT`；CI job 失败如实保留，不冒充 green |
| 内核版本/LTS 跟随与变更追溯（K-11） | 跟随基线 LTS；仅安全/关键修复入库；变更出公告并可追溯到发布版本 | 无公告或不可追溯时 K-11 标 `未闭环`，不写"已追溯"；变更影响说明缺失如实记录 |

## 7. 不做什么（本轮红线）

- 不在 M2.0 写内核代码、fragment、`.bbappend`、module 模板（只文档）。
- 不改 M1 的任何 tag（`m1.0`~`m1.4`）与 `release-m1`；不重做 M1 的 eSDK/部署/调试链路。
- 不创建 `feat-m2-*` 代码分支、不改 `kas/`、不写任何 recipe/配置代码。
- 不引入 self-hosted runner 假设；hosted runner + 预热镜像 + `GHCR_PAT` 沿用 M1 口径。
- 不伪造 CI/tag/日志；未验证写 `UNVERIFIED`；不把本地证据写成 CI 证据。
- 提交身份只用 `zeek.zhao <zeek.zhao@foxmail.com>`，不允许 AI 署名。

## 8. M2.0 决策记录（2026-12-02 人类拍板，已落实）

| # | 决策点 | 人类决定 / 最终结果 | 落实位置 |
|---|---|---|---|
| ① | PRD K 组原文 | 人类提供分享链接后**已取到 PRD 全文**（大窗口无头渲染），K-01~K-11 逐字原文回填，`UNVERIFIED` 消除；Markdown 存档 `docs/prd/yp-wrynose-prd-v0.1.md`。**发现 K 组实为 11 条，早期 prompt 转录漏了 K-10/K-11** | §0、§2、`docs/prd/` |
| ② | 三层 fragment 定义 | 早期按 Yocto 官方 `cfg/features/bsp` 假设；**PRD 原文取到后按 K-01 修正为「发行版基线 / BSP 硬件 / 产品增量」三层，加载顺序固定、后层不覆盖前层基线项**；Yocto `cfg/features/bsp` 仅作实现参考。K-02 目录为 `kernel-meta/<bsp>/cfg/*.scc` | §2 K-01/K-02、§4 M2.1 |
| ③ | 目标机形态 | **沿用 `qemux86-64`**（M1 已验证），不引入真实 BSP；与 PRD K-03「支持 QEMU 源码级调试」一致 | §2 K-03/K-04 |
| ④ | 内核 recipe | **用 `linux-yocto`**，不自建独立内核 recipe —— 与 PRD K-07 原文「内核 recipe 固定为 linux-yocto」一致 | §2 K-07 |
| ⑤ | K-06/K-08 P2 口径 | **同意**两者为 P2、不阻断 M2 出口（PRD 亦标 P2）；签名密钥不入库、CI 用 secret 注入，生成/轮换/吊销流程文档化 | §2 K-06/K-08、§6 风险表 |

> 五项决策已拍板并记录，PRD K 组原文（K-01~K-11）已回填，M2.0 出口判据（计划 v0.3 + 决策记录 + PRD 存档）达成。但本轮仍**只交付计划**：不打 M2 tag、不建 `feat-m2-*` 代码分支、不改 `kas/`、不写内核代码；待人类另行明确"启动 M2 实现"后再进入 M2.1。
