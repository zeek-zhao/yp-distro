# YP-M1-DES-D02 · D-02 `devtool ide-sdk` B 路径设计评审（换 pin / 非 fixed-setup SDK）

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-DES-D02 |
| 版本 | v1.0（设计评审，未实现） |
| 触发 | 人类 2026-12-01 在 YP-M1-AI-004 §3 选择 **B（继续修 / 换 pin）**，非 A（接受偏离） |
| 状态 | **设计评审 / 待决**，不含实现、不打 tag、不启 M2 |
| 基线 | `feat-m1.4-d08-ci` = `24dcac3`；`m1.3` = `f960e8c`；`release-m1` = `f960e8c` |
| 关联 | `docs/m1/evidence/ide-sdk-20261201.txt`（root cause）；`docs/m1/design/S2-esdk.md`；`docs/m1/deviations.md` DEV-M1-002；`docs/m1/acceptance.md` §11 |

## 1. 问题重述（root cause 已确凿，非本评审待解）

- D-02 验收含 `devtool ide-sdk` 可用；当前 `devtool ide-sdk --help` rc=2 `invalid choice`（`IDE_SDK_UNAVAILABLE`）。
- 根因（见 evidence）：`ide_sdk.py` **存在且已字节码编译**于 eSDK（非裁剪、非 PYTHONPATH、非包装器问题）；本 pin 上游 `ide_sdk.py::register_commands()` 首行 `if context.fixed_setup: return`——eSDK installer 下 `devtool` 以 `fixed_setup=True` 构造 `Context`，插件**故意不注册** `ide-sdk`。上游注释明示：eSDK 下运行 ide-sdk "would require skipping the bootstrapping ... not implemented"。
- cross 编译 + 部署（D-02 另一半）已通过；唯 `ide-sdk` 子项不可用。

## 2. 目标与判据（D-02 的 B 路径完成定义）

要关闭 D-02 并满足 B，必须同时满足：

1. `devtool ide-sdk --help` rc=0，且帮助中列出 `ide-sdk` 子命令（真实注册，非伪造 `--help`）；
2. 一次**最小 IDE 集成**：对一个现成 recipe（建议 `m4`，与 S2 smoke 一致）生成 VSCode/CMake 工程配置成功（如 `devtool ide-sdk <recipe> <target>` 产出 `.vscode/` 或 `CMakeLists.txt`），产物存在且非空；
3. 不 hack 包装器、不把 `devtool add/modify/build` 冒充 ide-sdk、不改 tag 历史；
4. eSDK 重新构建 / 换 pin 后可复现，证据落 `docs/m1/evidence/`，并更新 `deviations.md` DEV-M1-002 与 `acceptance.md` D-02 行。

## 3. 候选路径评估

| 路径 | 做法 | 可行性 | 成本/风险 | 对 M1 其它项影响 |
|---|---|---|---|---|
| **B1 换更高 pin** | 换到上游已为 fixed-setup 注册 `ide-sdk` 的 Yocto/poky 版本，重建 eSDK | 需先查目标版本 `ide_sdk.py::register_commands()` 是否移除/放宽 `fixed_setup` return；未验证前不可假设 | **高**：重建 eSDK（S2 记录 `populate_sdk_ext` 拉 llvm-native 3472 步 + clang-native 2282 步，耗时数十分钟至数小时、内存峰值高）；换 pin 牵动 kas/layer 版本、兼容性、D-01/03/04/05/09 需回归 | 高：可能动摇整个 M1 已通过项的证据链，需重新取证 |
| **B2 非 fixed-setup SDK 形态** | 提供可写的 build SDK（非 installer eSDK），使 `context.fixed_setup=False`，`ide-sdk` 正常注册 | 理论可行：`ide-sdk` 在普通 build 目录（非 eSDK installer）下本就可用；用 `oe-init-build-env` 后的 devtool 而非 eSDK devtool | 中：需在不改变"eSDK 可安装"验收的前提下，补一条"build 环境 devtool ide-sdk 可用"的形态；但 PRD D-02 明确要求 **eSDK** 内 ide-sdk，换形态可能被判偏离原意，需人类确认口径 | 中：不动现有 eSDK 与已通过项，但验收口径需人类裁定 |
| **B3 精简验证 pin 的 ide_sdk 后端** | 在本 pin 内补齐 bootstrapping（让 fixed-setup 也能跑 ide-sdk） | 低/不可取：上游明确"not implemented"，等于给 Yocto 打补丁 | **很高**：维护私有补丁、与 pin 绑定、后续升级冲突 | 高：偏离主线，不可持续 |

## 4. 推荐与风险

- **推荐先做 B1 的可行性预研（只读，不重建）**：在不动当前 pin 的前提下，查目标更高版本上游 `ide_sdk.py` 是否已为 fixed setup 注册 `ide-sdk`（WebFetch 上游源码 / 或只读拉取另一 pin 的该文件）。**仅当确认上游已支持**再评估重建 eSDK 的成本；若不支持，B1 出局。
- **B2 需人类裁定口径**：若 PRD D-02 的"eSDK 内 ide-sdk"可放宽为"devtool ide-sdk 在某可用 SDK 形态下可用"，B2 成本最低、不冲击已通过项；但这改变验收口径，必须由人类明确批准，不能单方认定。
- **B3 不建议**：私有补丁不可持续。

## 5. 关键风险与护栏

1. **不得回归已通过项**：换 pin / 重建 eSDK 后，D-01/03/04/05/06/08/09 的证据是否仍成立需逐项复核；不可默认继承。
2. **不打 tag / 不启 M2**：按 YP-M1-AI-004 §4，D-02 无最终结论期间不打 `m1.4`、`release-m1` 停在 `m1.3`、不启 M2。
3. **资源口径诚实**：重建 eSDK 若遇 OOM/超时，标 `RESOURCE_PARTIAL` 并如实记录，不写"已通过"。
4. **不伪造**：任何 `--help` 伪造、包装器 hack、把 add/modify/build 冒充 ide-sdk 的做法一律禁止（延续 M1.3 口径）。

## 6. 建议的下一步（待人类确认）

1. 人类确认 B1 / B2 路径选择（B1 需先只读预研；B2 需裁定验收口径）。
2. 若 B1 预研通过：开独立分支 `feat-m1.5-ide-sdk-pin`，先写实施计划与回归清单，再重建 eSDK、补 D-02 证据。
3. 若 B2 获批：更新 plan/deviations 的 D-02 口径，补 build 环境 ide-sdk 最小集成证据。
4. 两条路径任一成功并回归 M1 其它项后，再回到 `m1.4`/`m1.5` 发布讨论。

## 7. 结论

本评审仅评估 B 路径，不给实现。当前状态：**D-02 仍部分通过、DEV-M1-002 保留、不打 m1.4、不启 M2**。B1 可行性预研与 B2 口径裁定为待人类决策的两个前置项。
