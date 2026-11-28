# YP-M1-DES-006 · M1-S3E D-05-c debuginfod/minidebuginfo 闭环设计

| 项 | 值 |
|---|---|
| 文档编号 | YP-M1-DES-006 |
| 版本 | v1.1（设计评审 + 实测证据回填；D-05-c PASSED） |
| 状态 | Approved（D-05-c 已闭环，实测见 `docs/m1/reviews/RV-M1-S3E.md` §3 与 `docs/m1/evidence/debuginfod-minidebuginfo-20261128.txt`） |
| 责任人 | zeek.zhao |
| 关联 | `docs/m1/plan.md` §M1-S3 §5 §7（第 4 条确认项）；上游 S3=`b858798`、S4=`f881748`；DES-004（S3 设计）§1 D-05 分层口径；评审 `docs/m1/reviews/RV-M1-S3E.md` |
| 覆盖 | D-05-c：debuginfod 本地服务 + minidebuginfo（`.gnu_debugdata`）实测证据；把 S3 的 UNVERIFIED 升级为可复现 PASSED，使 D-05 可按 plan §7 判定 |
| 基线 | `feat-m1-dev-platform`=`f881748`（S4 已合入并 push） |

## 1. 目的与不做的事

**目的**：关闭 S3 遗留的 D-05-c。用真实工具链证明两件事——(1) `debuginfod` 本地服务能按 build-id 向宿主 gdb 提供 debuginfo，使**剥离符号表的二进制**仍能定位源码行；(2) `minidebuginfo`（`.gnu_debugdata` 段）能在无 DWARF 的 stripped 二进制上恢复函数符号。二者给出真实日志证据，取代 DES-004 的 `UNVERIFIED`，使 D-05 整体可按 plan §7 第 4 条由「未闭环」升级为「闭环」。

**不做**：
- 不全局启用 `DISTRO_FEATURES:append = " debuginfod minidebuginfo"` 重建 dev 镜像（会改变全镜像 `do_package` hash → 全量重编；S1/S2 实测首编 3h+ 且归档 xz OOM，沙箱 8G cgroup）。本 Stage 用**独立的本地最小 debuginfod 服务 + 手工 minidebuginfo 注入**取证，等价于 oe-core 机制，不伪造证据。
- 不改 S0–S4 脚本/证据、不改 M0/M0.1 结论与 tag、不建 M2、不打 `m1.0`（S5）。
- 不把 D-05-b（宿主 gdb 加载本地 `-g` 符号）冒充 D-05-c；D-05-c 的判据必须是**无符号表二进制 + 外部 debuginfo 来源**。
- 不引入 remote/public debuginfod 服务，仅本地最小服务（plan §7「先做本地最小服务」）。

## 2. 输入与前提（设计前真实探测，非推测）

### 2.1 工具链探测结果（2026-11-28 容器内 + 宿主）

| 事实 | 证据 | 对方案的影响 |
|---|---|---|
| 宿主 gdb = GNU gdb 15.0.50（Ubuntu），`show debuginfod enabled` → `ask` | `gdb --version`、`gdb -batch -ex 'show debuginfod enabled'` | 宿主 gdb 原生支持 debuginfod，可用 `DEBUGINFOD_URLS` + `set debuginfod enabled on` 走外部 debuginfo |
| `debuginfod`/`debuginfod-find` = elfutils 0.194（`sysroots-components/x86_64/elfutils-native/usr/bin/`） | `--version` 输出 `debuginfod (elfutils) 0.194` | 服务程序可用；支持 `-F`（ELF/DWARF 扫描）、`-R`（RPM 扫描）、`-d`（sqlite）、`-p`（端口） |
| debuginfod 二进制依赖 native 库，需 `LD_LIBRARY_PATH` 含 `sysroots-components/x86_64/*/usr/lib` | 直接运行报 `libmicrohttpd.so.12 not found`；加 `x86_64/*/usr/lib` 后 `--version` 正常 | 脚本须构造 native 库路径；**不可**混入 `x86-64-v3`（目标 glibc 2.41）否则 `__nptl_change_stack_perm` 符号冲突 |
| 容器为 bridge 网络，IP `172.17.0.2`，宿主可达 | `docker inspect` NetworkMode=bridge；宿主 `curl http://172.17.0.2:8003/...` → HTTP 200 | debuginfod 服务绑 `0.0.0.0:PORT`，宿主 gdb 用容器 IP 作 URL；脚本自动探测容器 IP |
| `debuginfod -F` 可按 build-id 索引独立 ELF/DWARF 文件 | PoC：`-F -d did.sqlite -p 8003 <feed>`，日志 `GET /buildid/<bid>/debuginfo 200 17112` | 无需全量 rpm feed；用 yp-demo 自带 debuginfo 建最小 feed 即可 |
| oe-core `inject_minidebuginfo()` 真实代码路径 | `meta/lib/oe/package.py:888`：`xz` 压缩符号表 → `objcopy --add-section .gnu_debugdata` | minidebuginfo 注入用相同机制（objcopy + xz），非伪造 |
| `gcc/readelf/objcopy/strip/xz` 均在容器 PATH | `which` 全部命中 | 可在容器内编译带 `-g -Wl,--build-id=sha1` 的 yp-demo 并造 stripped/debuginfo/minidebug 三态 |

### 2.2 PoC 已验证的三态对照（设计输入，非最终证据）

| 二进制形态 | 外部来源 | `info functions yp_demo_main` | `info line` / `list` 源码行 |
|---|---|---|---|
| stripped（`strip --strip-all`） | 无 | `Function ... not defined` | 无 |
| stripped + `.gnu_debugdata`（minidebuginfo） | 无 | `0x1149 yp_demo_main`（符号恢复） | 无（minidebuginfo 设计只含符号表，符合预期） |
| stripped | debuginfod 服务（按 build-id） | 符号可见 | `Line 2 of ".../yp-demo.c" starts at 0x1149` + `list` 打印源码 |

→ 三态差异证明 D-05-c 的两个子能力各自独立成立；最终证据由实现脚本产出并归档。

### 2.3 资源口径（延续 S3/S4 `RESOURCE_PARTIAL`）

宿主标称 `nproc=32`、`MemTotal≈128GiB`、docker info `NCPU=32`；容器 `NanoCpus=0 Memory=0 CpuQuota=0`；嵌套沙箱 shell cgroup `memory.max=8G`（S1/S2 OOM 根因）。本 Stage 只做轻量 gcc 编译 + 本地 debuginfod 服务（~16M 索引），不跑 bitbake，标 `RESOURCE_PARTIAL`，不写 full-quota。

## 3. 方案设计

### 3.1 拓扑

```
容器 yp-m1-build (bridge 172.17.0.2)              宿主 sandbox
  /work/d05c/                                        /tmp/d05c-host/
    yp-demo.c (内置)                                  yp-demo-stripped (docker cp)
    yp-demo (-g, --build-id=sha1)                     yp-demo-minidebug
    feed/yp-demo.debug (objcopy --only-keep-debug)    gdb 15.0.50
    yp-demo-stripped (strip --strip-all)              DEBUGINFOD_URLS=http://172.17.0.2:<port>
    yp-demo-minidebug (+ .gnu_debugdata)                    |
    db/did.sqlite                                           | HTTP GET /buildid/<bid>/debuginfo
    debuginfod -F -d db/did.sqlite -p <port> feed ----------+
```

### 3.2 `scripts/dev/debuginfod-smoke.sh`（新增，宿主侧驱动 + docker exec 容器内建 feed）

- 参数：`--container <name>`（默认 `yp-m1-build`）、`--workdir <path>`（容器内工作目录，默认 `/work/d05c`）、`--port <p>`（默认 8002，宿主可达端口）、`--gdb <path>`（默认 PATH gdb）、`--log <path>`、`--keep`（保留服务用于复查）、`--help`。
- 行为：
  1. 容器内写内置 `yp-demo.c`（`yp_demo_main()` 打印 `YP_DEMO_MARKER`）；
  2. `gcc -g -O0 -Wl,--build-id=sha1` 编译，读 build-id；
  3. `objcopy --only-keep-debug` 生成 `feed/yp-demo.debug`；`strip --strip-all` 生成 `yp-demo-stripped`；
  4. `objcopy` 去 DWARF 段 + `xz -c` + `objcopy --add-section .gnu_debugdata` 生成 `yp-demo-minidebug`；
  5. 构造 `LD_LIBRARY_PATH=<container x86_64 native libs>`，起 `debuginfod -F -d <db> -p <port> <feed>`，探测容器 IP；
  6. `docker cp` stripped/minidebug 二进制到宿主临时目录；
  7. 宿主 gdb 三段批处理：
     - `set debuginfod enabled off` + stripped → 断言**无符号**（负向对照 `DBG_NOSYM_NEG`）；
     - stripped + minidebug（无 debuginfod）→ 断言**符号恢复**（`MINIDEBUGINFO_OK`）；
     - stripped + `DEBUGINFOD_URLS=<container-ip>:<port>` → `info line` + `list` 断言源码行（源文件名/行号）（`DEBUGINFOD_LINE_OK`，同时 `debuginfod-find debuginfo <bid>` 命中记为 `DEBUGINFOD_FIND_OK`）；
  8. 打印 `D05C_OK` 汇总；任一断言失败 `D05C_FAIL reason=...` 非 0。
- 服务清理：默认 trap 退出时 kill debuginfod；`--keep` 保留并打印 PID/IP/port 供复查。

### 3.3 设计取舍：为何不重建 dev 镜像启用 DISTRO_FEATURES

DES-004 §2.3 已记录 oe-core 代码路径真实，但全局启用触发全镜像 `do_package` hash 变化 → 全量重编（S2 实测 3h+ 且归档 xz OOM）。D-05-c 的验收判据（plan §5）是「debuginfod/minidebuginfo 有证据」，不是「dev 镜像必须用 DISTRO_FEATURES 编出」。本设计用 oe-core 同款机制（elfutils-native debuginfod 服务 + objcopy/xz 注入 `.gnu_debugdata`）在最小 feed 上取证，证据等价且可复现，避开 OOM；不得写「dev 镜像已全局启用 debuginfod/minidebuginfo」。

### 3.4 与 D-05-b 的边界

- D-05-b：宿主 gdb 加载**本地带 `-g` 二进制**（DES-004 §3.3，`GDB_BREAKPOINT_HIT` + `SOURCE_LINE_OK`）——已通过。
- D-05-c：**无符号表二进制**，符号/行号来自 debuginfod 服务或 minidebuginfo 段——本 Stage 新增。
- 两者独立取证；D-05 整体通过 = a + b + c 三段均有证据。

## 4. 失败模式与检测

| # | 失败模式 | 检测信号 | 处理 |
|---|---|---|---|
| F1 | 容器不存在/未运行 | `docker inspect` 非 0 | `D05C_FAIL reason=container not running`，提示先起 `yp-m1-build` |
| F2 | debuginfod 缺 native 库 | `libmicrohttpd.so.12 not found` / `__nptl_change_stack_perm` | 只加 `x86_64/*/usr/lib`，排除 `x86-64-v3`；仍失败开 ISS |
| F3 | 宿主到容器端口不通 | `curl HTTP 000` / gdb `No route` | 自动探测容器 IP；仍失败 `D05C_FAIL reason=debuginfod unreachable` |
| F4 | debuginfod 未按 build-id 索引 | `debuginfod-find` 非 0 / 日志无 `GET /buildid/... 200` | 确认 `-F` + feed 含 debuginfo + build-id 一致；开 ISS |
| F5 | stripped 二进制 accidentally 带符号 | 负向对照出现符号 → `DBG_NOSYM_NEG` 反而不成立 | 检查 `strip --strip-all`，重建 |
| F6 | minidebuginfo 段注入失败 | `readelf -S` 无 `.gnu_debugdata` / gdb 无符号 | 核对 `objcopy --add-section` + `xz -c`；开 ISS |
| F7 | gdb 未启用 debuginfod | `show debuginfod enabled` = `ask`/`off` 且未 set on | 脚本显式 `set debuginfod enabled on` + `DEBUGINFOD_URLS`；仍失败开 ISS |
| F8 | 源码路径不可读 | `list` 无行号，报 `Source file ... not found` | debuginfod 返回 DWARF 中编译路径 `/work/d05c/yp-demo.c`，宿主无该路径 → 用 `set substitute-path` 映射到宿主 cp 的源码目录 |
| F9 | 校验脚本漂移 | `gate.sh`/`check-vars.sh` 非 0 | 新增脚本不改受保护变量行；复跑 drift=0；`bash -n` 全通过 |

## 5. 验收命令与期望输出

```bash
bash -n scripts/dev/debuginfod-smoke.sh
bash scripts/dev/debuginfod-smoke.sh --container yp-m1-build \
  --log /tmp/d05c-smoke.log
# 期望（真实输出）：
# BUILD_ID=<sha1>
# DBG_NOSYM_NEG stripped binary has no symbol (expected)
# MINIDEBUGINFO_OK symbol=yp_demo_main via .gnu_debugdata
# DEBUGINFOD_FIND_OK buildid=<bid>
# DEBUGINFOD_LINE_OK line=<n> file=yp-demo.c
# D05C_OK debuginfod + minidebuginfo closed
bash scripts/gate.sh && bash scripts/check-vars.sh   # GATE_PASS / VARS_OK drift=0
```

**证据要求**：`BUILD_ID`；stripped/minidebug/debuginfo 三态 `readelf -S` 段差异；debuginfod 服务日志 `GET /buildid/<bid>/debuginfo 200`；`debuginfod-find` 命中路径；宿主 gdb 三段批处理原始输出（负向无符号、minidebug 符号恢复、debuginfod 源码行 + `list`）；容器 IP/端口、`LD_LIBRARY_PATH` 口径；`D05C_OK`。任何未跑命令在 RV 写 `UNVERIFIED`。

## 6. 回滚

删除 `scripts/dev/debuginfod-smoke.sh`、本文与评审文档即可；不改 S0–S4 脚本/证据、不改 base.yml/M0 文件/配置/tag、不建 M2、不打 `m1.0`。容器内 `/work/d05c`、宿主 `/tmp/d05c-host`、debuginfod 进程/日志均为临时产物，不在仓库回滚范围，可按需删除。无跨 Stage 影响。

## 7. 变更记录

| 版本 | 日期 | 变更 | 作者 |
|---|---|---|---|
| v1.0 | 2026-11-28 | 新建 D-05-c 闭环设计：debuginfod 本地服务 + minidebuginfo 注入实测；含 PoC 三态对照、为何不重建镜像的取舍、失败模式与验收 | zeek.zhao |
| v1.1 | 2026-11-28 | 回填实测结论：D-05-c 由 UNVERIFIED 升级 PASSED（`D05C_OK`，证据见 RV-M1-S3E §3 + evidence 归档），状态转 Approved | zeek.zhao |
