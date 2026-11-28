# YP-M1-RV-009 · M1-S7 真四步 CI E2E 四问评审

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-RV-009 |
| 版本 | v1.0（设计评审；实测与回填待实现提交） |
| 评审对象 | M1.2 真四步 CI E2E：预热镜像、four-step --ci + build-demo、workflow E2E、3/3 green、P1 补证；设计 DES-008；提示词 YP-M1-AI-002 |
| 评审人 | zeek.zhao |
| 评审日期 | 2026-11-28 |
| 关联 | `docs/ai/m1.2-d09-e2e-prompt.md`；`docs/m1/design/S7-m12-d09-e2e.md`（DES-008）；`m1.1`=`39b349f`；分支 `feat-m1.2-d09-e2e`=`da322cd` |
| 结论 | 设计评审通过（Q1–Q4）。设计前真实探测已确认四步链路本地端到端可行（`DEPLOY_OK`+`GDB_BREAKPOINT_HIT`+`SOURCE_LINE_OK`）、工具链可 apt 补齐、GHCR 可推送；主要风险在预热镜像体积 vs hosted 磁盘。实测证据、3/3 CI run 与 m1.2 发布待 §3 回填 |

## 1. 四问自评

**Q1 覆盖需求**：提示词 §2（预热镜像）、§3（four-step 真跑四步+build-demo）、§4（workflow E2E+3/3）、§5（D-01/02/08）、§6（验收发布）五项均有对应设计：DES-008 §3.1/3.2/3.3/3.4。目标单一——D-09 由"部分通过"升为"通过"，证据来自 CI 真四步。不改 M0/M0.1、不动 m1.0/m1.1、不建 M2。✅

**Q2 真实证据**：设计前探测全部真实命令输出——宿主 32c/128G/66G 可用、基础镜像 Ubuntu 24.04 jenkins UID1000、缓存构成（downloads 6.4G/sstate-dev 5.9G/eSDK 9.5G 含 sysroots 3.0G）、apt 补装 qemu 8.2.2/ssh/scp/gdb 成功、GHCR 登录成功、SDK 交叉编译 yp-demo（带 debug_info/build-id）成功、**本地 Step3 `DEPLOY_OK`+`YP_DEMO_MARKER`、Step4 `GDB_BREAKPOINT_HIT`+`SOURCE_LINE_OK`+`GDB_CONNECT_OK`**。不把本地证据冒充 CI，明确分列。命令与输出见 §3（实现后回填）与设计 §2。✅

**Q3 失败模式清晰**：DES-008 §5 列出 F1–F7——镜像拉取/磁盘不足直接失败不 fallback（F1）、镜像过大触发裁剪（F2）、Step1 超时、Step3 sshd 超时、Step4 gdb 断言失败逐级 cascade、F6 复制仓库误带大目录（探测中真实发生并已清理，写入设计教训）、P1 补证失败保留偏离。每条有具体捕获与诚实记录要求，不用重试后的 green 冒充 3/3。✅

**Q4 回滚可行**：撤销 workflow/four-step/build-demo/Dockerfile/make-prewarm + acceptance 回填即可；m1.2 tag 按"更正版不撤销"不移动；m1.0/m1.1/S0–S6/M0/tag 不动、不建 M2、不引入 self-hosted、不在 hosted 跑全冷构建（plan §3.4）。✅

## 2. 设计评审结论

四问通过。方案与审计 RV-M1-AUDIT-001、提示词 YP-M1-AI-002、plan §3.4 一致：D-09 升级的唯一合法证据是 CI 真四步，本地预检仅用于降低盲目推送风险，不作验收证据。接受磁盘红线风险（提示词 §2.2），按 §3.1 裁剪 + §3.4 预检 + §5 F1/F2 诚实处理；若 hosted 客观无法容纳镜像，D-09 保持部分通过，不伪造 3/3，不打 m1.2。

## 3. 实测证据（实现提交后回填）

（待回填：预热镜像 Dockerfile/make-prewarm.sh 与 `PREWARM_IMAGE_OK` 自检输出、digest 与 uncompressed size、four-step --ci 负向/正向测试、build-demo 的 `YP_DEMO_BUILD_OK`、workflow 改造 YAML 解析与真四步 job 日志、`FOUR_STEP_OK steps=1,2,3,4` 来自 CI、3 个 run id/event/head_sha/job 结论、D-01/02/08 升级或保留偏离逐项、`GATE_PASS`/`VARS_OK`、`m1.2` tag + release-m1 快进且 m1.0/m1.1 不动；并据此产出 m1.2。）

## 4. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 M1.2 设计四问评审 + 设计前真实探测证据；实测与发布待回填 | zeek.zhao |
