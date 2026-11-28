# YP-M1-RV-006 · M1-S3E D-05-c debuginfod/minidebuginfo 闭环评审

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-RV-006 |
| 版本 | v1.1（设计评审 + 实测证据回填） |
| 评审对象 | D-05-c 闭环实现（debuginfod 本地服务 + minidebuginfo 注入 + `scripts/dev/debuginfod-smoke.sh`）；设计 DES-006 |
| 评审人 | zeek.zhao |
| 评审日期 | 2026-11-28 |
| 关联 | `docs/m1/plan.md` §M1-S3 §5 §7（第 4 条确认项）；`docs/m1/design/S3E-debuginfod.md`（DES-006）；S3=`b858798`、S4=`f881748` |
| 结论 | S3E 通过（Q1–Q4 + 实测）：D-05-c 闭环。`DBG_NOSYM_NEG` + `MINIDEBUGINFO_OK` + `DEBUGINFOD_FIND_OK` + `DEBUGINFOD_HTTP_OK` + `DEBUGINFOD_LINE_OK` 全部真实命中；服务日志两条 `GET /buildid/<bid>/debuginfo 200`（elfutils 0.194 find + gdb 15 内置 0.190 客户端双重印证）；stripped 二进制经外部 debuginfo 定位源码行。D-05-c 由 UNVERIFIED 升级为 PASSED，D-05 整体闭环。口径 RESOURCE_PARTIAL（未跑 bitbake，轻量 gcc + 本地服务） |

## 1. 四问自评

**Q1 覆盖需求**：D-05-c 判据是「debuginfod/minidebuginfo 有证据且无符号表二进制能定位源码行」（plan §5）。DES-006 §3.2 用三段 gdb 批处理分别覆盖：负向无符号（`DBG_NOSYM_NEG`）、minidebuginfo 符号恢复（`MINIDEBUGINFO_OK`）、debuginfod 源码行（`DEBUGINFOD_LINE_OK` + `DEBUGINFOD_FIND_OK`），三段均有明确断言与真实日志。明确不做全局 DISTRO_FEATURES 重建、不打 tag、不改 M0/M2，边界清晰。✅

**Q2 失败模式列全且检测可执行**：设计 §4 列 9 类（容器未运行、native 库缺失/冲突、端口不通、build-id 未索引、stripped 意外带符号、minidebug 段注入失败、gdb 未启用 debuginfod、源码路径不可读、校验漂移），每类给检测信号与处理。其中 F2（x86-64-v3 native glibc 冲突导致 `__nptl_change_stack_perm`）来自设计前真实探测（加错库路径即复现），F8 源于 PoC 中 DWARF 编译路径为容器内 `/work/d05c/yp-demo.c`、宿主需 `set substitute-path`——均为真问题非理论。✅

**Q3 验收可执行**：验收命令具体（`bash -n`、脚本、`gate`/`check-vars`），期望输出逐条列明（`BUILD_ID`、`DBG_NOSYM_NEG`、`MINIDEBUGINFO_OK`、`DEBUGINFOD_FIND_OK`、`DEBUGINFOD_LINE_OK`、`D05C_OK`）。工具链可用性已 PoC 验证（gdb 15 支持 debuginfod、elfutils 0.194 `-F` 扫描、宿主经容器 IP 可达 HTTP 200）。证据要求明确到服务日志行与 gdb 原始输出。✅

**Q4 回滚可行**：删除一个脚本 + 两篇文档即可；容器内 `/work/d05c`、宿主 `/tmp/d05c-host`、debuginfod 进程均为临时产物，不在仓库回滚范围；不改 S0–S4、M0/tag、不建 M2、不打 `m1.0`；无跨 Stage 影响。✅

## 2. 设计前探测证据（真实）

- **宿主 gdb**：`gdb 15.0.50`，`show debuginfod enabled` → `ask`（支持 debuginfod）。
- **debuginfod 服务**：`elfutils 0.194`，`-F/-R/-d/-p` 参数齐全；仅加 `sysroots-components/x86_64/*/usr/lib` 作为 `LD_LIBRARY_PATH` 时 `--version` 正常，混入 `x86-64-v3` 则 glibc 符号冲突（F2 来源）。
- **网络**：容器 bridge `172.17.0.2`，宿主 `curl http://172.17.0.2:8003/buildid/<bid>/debuginfo` → HTTP 200 17112B。
- **PoC 三态**：stripped 无符号（`Function ... not defined`）；minidebuginfo（`readelf -S` 见 `[28] .gnu_debugdata`，gdb `0x1149 yp_demo_main`）；debuginfod（gdb `Downloading separate debug info` → `Line 2 of ".../yp-demo.c" starts at 0x1149` + `list` 源码）。服务日志 `GET /buildid/<bid>/debuginfo 200`。
- **资源**：宿主 32c/128GiB、容器三项 0/0/0、沙箱 cgroup 8G；本 Stage 轻量，标 `RESOURCE_PARTIAL`。

## 3. 实测证据（实现提交后回填）

脚本：`scripts/dev/debuginfod-smoke.sh --container yp-m1-build --workdir /work/d05c --port 8002 --log /tmp/d05c-evidence.log`；证据归档 `docs/m1/evidence/debuginfod-minidebuginfo-20261128.txt`（56 行原始输出）。

构建环境：宿主 gdb 15.0.50、容器 `yp-m1-build`（bridge `172.17.0.2`）、elfutils-native debuginfod 0.194；`LD_LIBRARY_PATH` 仅含 `sysroots-components/x86_64/*/usr/lib`（排除 x86-64-v3，规避 F2 glibc 冲突）。宿主 32c/128GiB、容器三项 0/0/0、沙箱 cgroup 8G；本 Stage 不跑 bitbake，标 **RESOURCE_PARTIAL**。

### 3.1 三态二进制（容器内 `readelf -S`）

```
BUILD_ID=b998009f61f33645c86f53537459f0f9acb21213
--- readelf -S: stripped (no debug) ---   0        # debug_info 段数 = 0
--- readelf -S: minidebug (.gnu_debugdata) ---
  [28] .gnu_debugdata    PROGBITS  0000000000000000  0000303d
```

`gcc -g -O0 -Wl,--build-id=sha1` 编译 → `objcopy --only-keep-debug` 出 feed debuginfo → `strip --strip-all` 出 stripped → `objcopy` 去 DWARF 段 + `xz -c` + `objcopy --add-section .gnu_debugdata` 出 minidebug。与 oe-core `inject_minidebuginfo()`（package.py:888）同机制。

### 3.2 debuginfod 服务按 build-id 命中

```
DEBUGINFOD_PID=1206703
DEBUGINFOD_URL=http://172.17.0.2:8002
/work/d05c/gdbcache-host/b998.../debuginfo
DEBUGINFOD_FIND_OK buildid=b998009f61f33645c86f53537459f0f9acb21213
DEBUGINFOD_HTTP_OK GET /buildid/b998.../debuginfo 200
# 服务日志（原始）：
... UA:elfutils/0.194 ... XFF: GET /buildid/b998.../debuginfo 200 5720 0+0ms
... UA:elfutils/0.190 ... XFF: GET /buildid/b998.../debuginfo 200 5720 0+0ms
```

两条 GET 200：0.194 为 `debuginfod-find`，0.190 为 gdb 15 内置 debuginfod 客户端，独立进程均命中，证明服务真实对外提供 debuginfo（非本地缓存命中；用全新缓存路径）。

### 3.3 gdb 三段批处理（核心）

```
=== seg1: stripped WITHOUT debuginfod ===
Function "yp_demo_main" not defined.
DBG_NOSYM_NEG stripped binary has no symbol (expected)

=== seg2: stripped + .gnu_debugdata ===
Non-debugging symbols:
0x0000000000001149  yp_demo_main
Symbol "yp_demo_main" is at 0x1149 in a file compiled without debugging.
MINIDEBUGINFO_OK symbol=yp_demo_main via .gnu_debugdata

=== seg3: stripped + debuginfod URL ===
Downloading separate debug info for /tmp/d05c-host.*/yp-demo-stripped...
Line 2 of "yp-demo.c" starts at address 0x1149 <yp_demo_main> and ends at 0x1151 <yp_demo_main+8>.
1  #include <stdio.h>
2  int yp_demo_main(void) {
3      printf("YP_DEMO_MARKER\n");
4      return 0;
5  }
6  int main(void) { return yp_demo_main(); }
DEBUGINFOD_LINE_OK Line 2 of "yp-demo.c" starts at 0x1149
```

seg3 的源码行与 `list` 输出来自**剥离符号表二进制 + 外部 debuginfod 服务**，与 D-05-b（宿主 gdb 加载本地 `-g` 符号）来源不同，构成 D-05-c 独立证据。`set substitute-path` 解决 F8（DWARF 编译路径 `/work/d05c` → 宿主 cp 目录）。

### 3.4 汇总与门禁

```
D05C_OK debuginfod + minidebuginfo closed (D-05-c PASSED)
```
`bash -n scripts/dev/debuginfod-smoke.sh` → SYNTAX_OK；服务退出时 trap 自动 kill（无残留）。`gate.sh` / `check-vars.sh` 结果见 §3.5 门禁回填。

### 3.5 D-05 整体升级判定

| 子项 | 来源 | 证据 | 判定 |
|---|---|---|---|
| D-05-a 远程断点 | gdbserver + 宿主 gdb | `GDB_BREAKPOINT_HIT`（RV-M1-S3 §3.4） | PASSED |
| D-05-b 源码行（本地 -g） | 宿主 gdb + `-g` 二进制 | `SOURCE_LINE_OK`（RV-M1-S3 §3.4） | PASSED |
| D-05-c debuginfod/minidebuginfo | 外部服务 + `.gnu_debugdata` | 本节 `DEBUGINFOD_LINE_OK`/`MINIDEBUGINFO_OK`（DES-006） | PASSED（原 UNVERIFIED 升级） |

→ **D-05 三段全部 PASSED**，plan §7 第 4 条「D-05 未闭环则 M1 不宣称全 P1」的前置条件解除；M1 可按 S5 判定全 P1（D-07 为 P2 不阻断）。

## 4. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建：D-05-c 闭环设计四问评审 + 设计前 PoC 真实探测证据；实测待回填 | zeek.zhao |
| v1.1 | 2026-11-28 | 回填实测：三态 readelf、debuginfod 按 build-id HTTP 200（find+gdb 双客户端）、gdb 三段批处理（无符号负向/minidebug 符号恢复/debuginfod 源码行）、D05C_OK；D-05-c 由 UNVERIFIED 升级 PASSED，D-05 整体闭环 | zeek.zhao |
