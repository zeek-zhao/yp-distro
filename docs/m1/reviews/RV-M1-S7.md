# YP-M1-RV-009 · M1-S7 真四步 CI E2E 四问评审

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-RV-009 |
| 版本 | v1.2（D-09 收口：瘦身镜像 + GHCR_PAT 解 403/磁盘，连续 3 次 CI run gate+e2e 全 green，D-09 闭环、打 m1.2） |
| 评审对象 | M1.2 真四步 CI E2E：预热镜像、four-step --ci + build-demo、workflow E2E、3/3 green、P1 补证；设计 DES-008；提示词 YP-M1-AI-002 |
| 评审人 | zeek.zhao |
| 评审日期 | 2026-11-28（设计评审）；2026-11-30（实测回填 + D-09 收口） |
| 关联 | `docs/ai/m1.2-d09-e2e-prompt.md`；`docs/m1/design/S7-m12-d09-e2e.md`（DES-008）；`m1.1`=`39b349f`；分支 `feat-m1.2-d09-e2e` 收口 =`f8e07b4` |
| 结论 | 设计评审通过（Q1–Q4）；**D-09 闭环**：瘦身镜像 12.04G + repo secret `GHCR_PAT` 解决 GHCR 403 与 14G SSD，连续 3 次真实 CI run（`46407896191`/`46407906639`/`46410225982`，同一 HEAD `f8e07b4`）gate+e2e 全 success，`FOUR_STEP_OK steps=1,2,3,4` 来自 CI 日志，四步在 hosted 4c/16G 真跑。按 §2/提示词 §6.1/§6.2，D-09 升为通过、打 m1.2、release-m1 快进；D-01/02/08 仍部分通过，不写"全 P1 通过"、不伪造 green。详见 §3/§4 |

## 1. 四问自评

**Q1 覆盖需求**：提示词 §2（预热镜像）、§3（four-step 真跑四步+build-demo）、§4（workflow E2E+3/3）、§5（D-01/02/08）、§6（验收发布）五项均有对应设计：DES-008 §3.1/3.2/3.3/3.4。目标单一——D-09 由"部分通过"升为"通过"，证据来自 CI 真四步。不改 M0/M0.1、不动 m1.0/m1.1、不建 M2。✅

**Q2 真实证据**：设计前探测全部真实命令输出——宿主 32c/128G/66G 可用、基础镜像 Ubuntu 24.04 jenkins UID1000、缓存构成（downloads 6.4G/sstate-dev 5.9G/eSDK 9.5G 含 sysroots 3.0G）、apt 补装 qemu 8.2.2/ssh/scp/gdb 成功、GHCR 登录成功、SDK 交叉编译 yp-demo（带 debug_info/build-id）成功、**本地 Step3 `DEPLOY_OK`+`YP_DEMO_MARKER`、Step4 `GDB_BREAKPOINT_HIT`+`SOURCE_LINE_OK`+`GDB_CONNECT_OK`**。不把本地证据冒充 CI，明确分列。命令与输出见 §3（实现后回填）与设计 §2。✅

**Q3 失败模式清晰**：DES-008 §5 列出 F1–F7——镜像拉取/磁盘不足直接失败不 fallback（F1）、镜像过大触发裁剪（F2）、Step1 超时、Step3 sshd 超时、Step4 gdb 断言失败逐级 cascade、F6 复制仓库误带大目录（探测中真实发生并已清理，写入设计教训）、P1 补证失败保留偏离。每条有具体捕获与诚实记录要求，不用重试后的 green 冒充 3/3。✅

**Q4 回滚可行**：撤销 workflow/four-step/build-demo/Dockerfile/make-prewarm + acceptance 回填即可；m1.2 tag 按"更正版不撤销"不移动；m1.0/m1.1/S0–S6/M0/tag 不动、不建 M2、不引入 self-hosted、不在 hosted 跑全冷构建（plan §3.4）。✅

## 2. 设计评审结论

四问通过。方案与审计 RV-M1-AUDIT-001、提示词 YP-M1-AI-002、plan §3.4 一致：D-09 升级的唯一合法证据是 CI 真四步，本地预检仅用于降低盲目推送风险，不作验收证据。接受磁盘红线风险（提示词 §2.2），按 §3.1 裁剪 + §3.4 预检 + §5 F1/F2 诚实处理；若 hosted 客观无法容纳镜像，D-09 保持部分通过，不伪造 3/3，不打 m1.2。

## 3. 实测证据（2026-11-30 回填）

### 3.1 预热镜像（P0，已落地）

- `docker/m1-prewarm.Dockerfile` + `scripts/m1/make-prewarm.sh` 构建成功，`PREWARM_IMAGE_OK`。
- 构建宿主：`nproc=32`、`MemTotal=129308480 kB`（≈128G）。
- 实测修正（详见设计 §3.5）：eSDK **不 relocate**，保持 `/work/yp-sdk-test`（relocate 致 sstate 0% 命中、devtool build 卡死）；保留 `sstate-cache`、剔除 `tmp/work`（devtool-smoke 67s 通过）；hashserve 设 `auto`。
- 镜像 uncompressed **18.95G**（`IMAGE_UNCOMPRESSED_BYTES=20348534791`）；初版 `chown -R` 产生 20.5G copy-up 层达 40.8G，改 `COPY --chown=1000:1000` 后降至 18.95G。
- 层构成：downloads 6.84G + sstate/dev 6.21G + eSDK 6.59G + apt 工具 122M。
- GHCR tag：`m1.2`、`m1.2-05e4b0e`，manifest digest `sha256:7eed14efbeb918854af9965ba0312cefdc50be2b9fdb334d365752015713c2eb`，push 成功（PUSH_EXIT=0）。
- **F2 红线触发**：18.95G > 8G（设计阈值），且 > hosted 14G SSD——如实记录，不假装拉取成功。

### 3.2 four-step --ci + build-demo（P0，机制已落地并本地验证）

- `scripts/dev/four-step.sh --ci`：负向测试 `--ci --skip-build`/`--ci --allow-partial` 均 rc=2 拒绝；缺 `--sdk-env`/`--binary` 在 Step2 硬失败；stub 模式输出 `FOUR_STEP_OK steps=1,2,3,4`。
- `scripts/dev/build-demo.sh`：在真实 eSDK（`source environment-setup`，保留完整 `$CC --sysroot`）交叉编译 `yp-demo`，输出 `YP_DEMO_BUILD_OK`，build-id 与 `.debug_info` 齐全。（修复过一次 awk 取 `$CC` 首词丢 `--sysroot` 致 `stdio.h` 缺失的 bug。）
- 本地四步机制端到端（S7 设计前探测）：Step3 `DEPLOY_OK`+`YP_DEMO_MARKER`、Step4 `GDB_BREAKPOINT_HIT`+`SOURCE_LINE_OK`。本地证据不作 CI 证据。

### 3.3 workflow E2E + 3 次真实 CI run（P0，**未达 3/3**）

- `.github/workflows/m1-dev.yml` 改为 gate + e2e（needs: gate）真 E2E：拉预热镜像（无冷构建 fallback）、`git archive` 只复制跟踪文件、容器内真跑 `four-step.sh --ci`、断言 `FOUR_STEP_OK steps=1,2,3,4`、上传 step 日志。语法 YAML 解析通过。
- 修复过一次 gate 冲突：G3 "无缓存服务器" 把 sed 里的 `unix:///work/s2build/...hashserve.sock` 字面量误判为远程配置，致首轮 3 次 run 全在 gate 失败；改为通用 `s#^BB_HASHSERVE = .*#BB_HASHSERVE = "auto"#` 后本地 `GATE_PASS`。
- **3 次真实 run（同一最终 HEAD `03e547a`，无重试 green）**：

| run id | event | head_sha | gate | e2e | 失败步骤 |
|---|---|---|---|---|---|
| 46386622191 | push | 03e547a | success | failure | Pull prewarmed image |
| 46386637785 | workflow_dispatch | 03e547a | success | failure | Pull prewarmed image |
| 46386642534 | workflow_dispatch | 03e547a | success | failure | Pull prewarmed image |

- e2e 失败根因（日志实证）：runner `nproc=4`、`MemTotal=16366632 kB`（≈16G，确认 4c/16G/14G hosted 规格）；`docker pull` 返回 **403 Forbidden**——GHCR 包 `zeek-zhao/yp-distro/m1-prewarm` 为 private 且 `GITHUB_TOKEN`（packages:read）无权读取；此外镜像 18.95G > 14G SSD，即使权限修通也面临磁盘不足。workflow 按设计如实失败、无 fallback、未伪造 green。
- **结论**：D-09 未达 3/3，`FOUR_STEP_OK steps=1,2,3,4` **未来自 CI**。按设计 §2/提示词 §6.1，D-09 保持**部分通过**，不打 m1.2。

### 3.3b D-09 收口（2026-11-30，授权到位后）

§3.3 的 3 次失败 run 是**修复前**历史（GHCR 403）。授权到位后解除两卡点：

1. **GHCR 403**：包 `yp-distro/m1-prewarm` 是用户级私有包、未关联 repo，`GITHUB_TOKEN` 无权读 → 改 repo secret `GHCR_PAT`（PAT `read:packages`）登录，Login success。
2. **18.95G > 14G**：瘦身镜像到 12.04G（eSDK sstate symlink 去重 + 裁 linux-yocto.git 4.1G，devtool 仍 100% sstate 命中）；同时修 workflow 两处被 403 掩盖的代码 bug（ISS-M1-004 R5 `.rootfs.` 路径 / R6 chown）。瘦身镜像本地四步全绿后推 GHCR，`PREWARM_IMAGE_BYTES=9661460343`。

**连续 3 次真实 CI run（同一 HEAD `f8e07b4`，gate+e2e 全 success，四步真跑，`FOUR_STEP_OK` 来自 CI）**：

| run id | event | head_sha | gate | e2e | 四步耗时 |
|---|---|---|---|---|---|
| 46407896191 | push | `f8e07b4` | success | success | 291/241/13/4s |
| 46407906639 | workflow_dispatch | `f8e07b4` | success | success | 284/301/13/3s |
| 46410225982 | workflow_dispatch | `f8e07b4` | success | success | 338/395/17/4s |

三次 run 日志（`gh run view <id> --log`）实证 `STEP_{1..4}_END rc=0` + `FOUR_STEP_OK steps=1,2,3,4`。**D-09 由"部分通过"升为"通过"**（acceptance v1.3 §9）。

### 3.4 P1 补证（D-01/02/08）

| 项 | 结论 | 证据 |
|---|---|---|
| D-01 recipetool | **子项补证成功**（build env 下） | `oe-init-build-env` 后 `scripts/recipetool --help` rc=0；`recipetool create hello.c -o rt-smoke.bb` rc=0 生成 recipe。根因确认 DEV-M1-001 是"eSDK 裸 shell 未初始化 build env"，非工具不可用。devshell/python devshell 仍 UNVERIFIED（交互式，plan §M1-S2 不跑）→ D-01 整体仍部分通过 |
| D-02 ide-sdk | **保留偏离** | `devtool ide-sdk --help` 在本 pin 报 `invalid choice`（子命令不存在），`IDE_SDK_UNAVAILABLE` 属实，DEV-M1-002 不升级 |
| D-08 test_world | **本地补证成功**（32c/128G，非 CI） | `bitbake -S none world` rc=0，2007 recipes 0 errors、写出 task signature files、3m23s（`artifacts/m1/d07-d08/test-world.log`）；此前 8G 沙箱卡住的 `RESOURCE_PARTIAL` 子项已补。整项 D-08 仍按"核心判据已满足、test_world 本地补证"记部分通过，不冒充 CI |

### 3.5 发布结论（D-09 收口后）

- **D-09 闭环**：3 次真实 CI run 全 green、`FOUR_STEP_OK` 来自 CI（§3.3b），满足提示词 §6.1 必过项。
- `m1.0`/`m1.1` tag 不动；**打 m1.2** annotated tag（指向含本文档 v1.2 的收口最终提交；3 次 CI run 基于同分支代码提交 `f8e07b4`，其后为纯文档收口提交，无代码变更）、push；`release-m1` 快进到 m1.2，无 `--force`。
- 分支 `feat-m1.2-d09-e2e` 承载全部工件与如实回填（3 次收口 CI run 基于 HEAD `f8e07b4`）。
- D-01/02/08 仍部分通过，m1.2 acceptance 如实保留，**不写"全 P1 通过"**（提示词 §6.2）。
- M2 不启动（只能从 m1.2 拉，需人类确认剩余偏离）。未验证项与原因已在 §3.4 逐条列明。

## 4. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 M1.2 设计四问评审 + 设计前真实探测证据；实测与发布待回填 | zeek.zhao |
| v1.1 | 2026-11-30 | 实测回填：预热镜像 18.95G/F2 红线、four-step --ci + build-demo 本地验证、3 次真实 CI run gate success + e2e pull 403 失败（D-09 未达 3/3）、D-01 recipetool 补证/D-02/08 保留偏离；按 §2 不打 m1.2、release-m1 不动 | zeek.zhao |
| v1.2 | 2026-11-30 | D-09 收口：瘦身镜像 12.04G + GHCR_PAT 解 403/磁盘，连续 3 次 CI run gate+e2e 全 green（46407896191/46407906639/46410225982，FOUR_STEP_OK 来自 CI）；D-08 test_world 本地补证；D-09 升通过、打 m1.2、release-m1 快进；D-01/02/08 保留偏离不写全 P1 | zeek.zhao |
