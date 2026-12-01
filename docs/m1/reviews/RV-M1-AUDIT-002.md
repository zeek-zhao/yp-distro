# YP-M1-AUDIT-002 · M1.2 发布后审计

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-AUDIT-002 |
| 版本 | v1.0 |
| 审计对象 | `m1.2` = `3f1aecf`；代码提交 `f8e07b4`；`release-m1` = `3f1aecf` |
| 审计日期 | 2026-12-01 |
| 审计人 | zeek.zhao（代理复核） |
| 结论 | **D-09 通过成立，m1.2 发布有效；但 M1 全 P1 未达成，M2 不应启动。** 未发现 D-09 证据造假；发现 6 项文档/可复现性问题，均不否定 m1.2，但需在 M1.3 修正 |

## 1. 已验证事实

### 1.1 标签与发布线

```text
m1.0  = 7f771a1（annotated，冻结）
m1.1  = 39b349f（annotated，冻结）
m1.2  = 3f1aecf（annotated，tag 对象 93f1a9c）
release-m1 = 3f1aecf（快进，未 force）
```

- `m1.2` 指向文档收口提交 `3f1aecf`；3 次 CI 的代码 HEAD 为 `f8e07b4`，其后只有文档提交；
- `m1.2` 后 `bd736ab` 仅同步 S7 设计头，未改代码；
- `m1.0`/`m1.1` 均未移动。

### 1.2 三次 CI

GitHub Actions API 复核：

| run id | event | head_sha | gate | e2e | 结论 |
|---|---|---|---|---|---|
| `46407896191` | push | `f8e07b4` | success | success | green |
| `46407906639` | workflow_dispatch | `f8e07b4` | success | success | green |
| `46410225982` | workflow_dispatch | `f8e07b4` | success | success | green |

`46407896191` 的 e2e 日志实测含：

```text
PREWARM_IMAGE_BYTES=9661460343
=== STEP_1_END build rc=0 elapsed=291s ===
=== STEP_2_END devtool rc=0 elapsed=241s ===
=== STEP_3_END deploy rc=0 elapsed=13s ===
=== STEP_4_END gdbserver rc=0 elapsed=4s ===
FOUR_STEP_OK steps=1,2,3,4 workdir=/work/e2e
```

**D-09 判据成立**：CI 真跑四步，不是 echo；`FOUR_STEP_OK` 来自 CI 日志。此前的 `DEV-M1-003/004` 可以按“已闭环”处理。

## 2. 未达成项

| 项 | 现状 | 结论 |
|---|---|---|
| D-01 | `recipetool` 已在 build env 补证；`devshell`/`python devshell` 仍 UNVERIFIED | 部分通过 |
| D-02 | eSDK 构建/安装/交叉编译通过；`devtool ide-sdk` 在本 pin 报 `invalid choice` | 部分通过 / 偏离 |
| D-08 | check-layer 核心正/负向通过；`test_world` 本地 32c 跑通，但非 CI，且 acceptance 仍记部分通过 | 部分通过，待判据解释 |
| D-07 | P2，可选，不阻断 | 不阻断 |

因此：**m1.2 = D-09 收口版，不是 M1 全 P1 版。** `acceptance.md` v1.3 自己也写明“不得写 M1 全 P1 通过”。

## 3. 发现的问题

### F1 · acceptance §4 仍保留旧口径（中等）

`docs/m1/acceptance.md` §4 表格仍写：

- “CI hosted 全冷构建…D-09 因此部分通过（DEV-M1-003）”；
- 这与 v1.3 §9 的“D-09 通过、DEV-M1-003/004 闭环”直接矛盾；
- 旧行没有标“历史”。

同类问题：§6 末句“M1 出口句按诚实口径记未达成”仍是 m1.1 历史结论，没有标注“m1.1 当时；v1.3 已覆盖”。读者可能误判。

### F2 · traceability D-01/D-08 未同步（中等）

`docs/m1/traceability.md`：

- D-01 仍写“recipetool eSDK 内退出 1（DEV-M1-001）”，没有写 M1.2 已在 build env 补证；`devshell` 仍 UNVERIFIED 是对的。
- D-08 仍写“`test_world` 未跑”，没有写本地 32c/128G 已跑通；整项仍部分通过。
- D-09 已更新，但与 D-01/D-08 的新证据不一致。

### F3 · deviations 表未标闭环（中等）

`docs/m1/deviations.md` 表格中 `DEV-M1-003`/`DEV-M1-004` 仍以“未闭环”的复核条件呈现；文末追记才说已闭环。未来 AI 容易把 003/004 当仍开放，重复做 D-09。

### F4 · plan 的 M2 基线仍是 m1.0（高，影响立项）

`docs/m1/plan.md` §6 仍写：

- `m1.0` = M1 全部 P1 通过后的 tag；
- M2 从 `m1.0` 拉。

实际发布线已到 `m1.2`；`acceptance.md` §3 明确“M2 从 m1.2 拉”。两处冲突。若直接按 plan 建 M2，会从错误基线拉分支。

### F5 · workflow 头注释仍是 18.95G/14G（低）

`.github/workflows/m1-dev.yml` 顶部仍写“prewarmed image is 18.95G, exceeding 14G SSD”。实际已瘦身到 12.04G，CI 已成功拉取。注释不影响运行，但会误导后续维护者。

### F6 · 预热镜像用可变 tag，证据不可复现（中高）

workflow 拉取：

```text
ghcr.io/zeek-zhao/yp-distro/m1-prewarm:m1.2
```

这是可变 tag；`m1.2` 镜像日后若被重推，CI 可能拉到不同 digest，而 D-09 证据绑定的是 `sha256:2af79497...`。应改为：

```text
ghcr.io/zeek-zhao/yp-distro/m1-prewarm@sha256:2af79497c290adc3e981e559013e7948e1ca6ecb87e8fee93e375df3742d6f58
```

或使用不可变 `m1.2-<shortsha>` tag，并在 workflow/文档记录 digest。这是可复现性问题，不是 D-09 失败。

## 4. 判定

- `m1.2` 发布有效，D-09 通过成立；
- M1 全 P1 未达成，M2 **不应直接启动**；
- F1–F3 是文档漂移，F4 是基线冲突，F5 是注释漂移，F6 是镜像可复现性；
- 建议先做 M1.3：修文档、补 D-01 devshell、明确 D-02/D-08 结论；全部有结论后再决定 M2。

## 5. 建议下一步

1. 建 `feat-m1.3-close-p1`（从 `m1.2` 拉）；
2. 先修 F1–F5 文档一致性，不改历史证据；
3. D-01 补 pty devshell 证据；D-02 查 `ide-sdk` 插件/包装器根因，能修则修，不能修保留偏离；D-08 按 PRD 判据决定是否可判通过；
4. F6 把 CI 固定到 digest；
5. 全部有结论后再打 `m1.3`，`release-m1` 快进；M2 从 `m1.3` 拉，且先写 `docs/m2/plan.md`，不直接写内核代码。

具体执行提示词见 `docs/ai/m1.3-close-p1-prompt.md`。
