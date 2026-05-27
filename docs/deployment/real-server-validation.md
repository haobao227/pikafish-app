# 真实服务器联调验收清单

这份清单用于把 App、公网服务器、Pikafish Linux 引擎和 WebSocket 服务串起来验收。第一轮目标是确认核心链路稳定，不包含账号、付费、配额和复杂自动化运维。

## 服务器前置条件

- CentOS 服务器已开放服务端口，例如 `8787`。
- 服务器部署的是 Linux 原生 Pikafish 可执行文件，不使用 Windows `.exe`。
- `pikafish.nnue` 与引擎可执行文件在同一运行目录或配置中可访问。
- Node.js 版本满足服务端运行要求，`npm ci && npm run build` 可以通过。
- `.env` 中配置了真实 `ACCESS_KEY`，生产环境不要使用默认值。

## Pikafish Linux 引擎准备

在 CentOS 上使用源码编译 Linux 可执行文件：

```bash
cd /path/to/pikafish_source/src
make -j build ARCH=x86-64-avx2 COMP=gcc
```

如果服务器 CPU 不支持 AVX2，需要换成更保守的 `ARCH`。可以先运行源码目录里的架构检测脚本，或用 `make help` 查看可用目标。

部署时建议目录：

```text
server/runtime/pikafish/pikafish
server/runtime/pikafish/pikafish.nnue
```

并赋予执行权限：

```bash
chmod +x server/runtime/pikafish/pikafish
```

## 服务端基础验收

在服务器上启动服务后，先用命令行确认 HTTP 状态接口：

```bash
curl http://127.0.0.1:8787/healthz
curl -H "x-access-key: 你的ACCESS_KEY" http://127.0.0.1:8787/status
```

预期：

- `/healthz` 返回 `{"ok":true,"status":"ok"}`。
- `/status` 返回 `ok/status/serverTimeMs/uptimeMs/connections/engine/sessions`。
- `engine.max` 等于服务端配置的最大引擎进程数。
- `engine.queued` 初始应为 `0`。

## App 连接诊断

在 App 中进入：

```text
左上角菜单 > 连接诊断
```

点击“开始诊断”后会依次检查：

- HTTP 健康检查：由 `ws://` 自动换算为 `http://.../healthz`，或由 `wss://` 换算为 `https://.../healthz`。
- 状态接口：携带 `x-access-key` 请求 `/status`。
- WebSocket 握手：连接原始 `ws://` 或 `wss://` 地址，并发送 `hello`。

如果失败，优先看错误码：

- `AUTH_REQUIRED`：Access Key 错误或未发送。
- `SERVER_BUSY`：连接数达到上限，可以稍后重试或提高服务器配置。
- `RATE_LIMITED`：客户端发送消息太频繁。
- `INVALID_JSON` / `INVALID_MESSAGE`：客户端协议不匹配。
- `SESSION_FAILED`：分析会话或引擎启动失败。

## 核心功能验收

每次改服务器配置或引擎文件后，按下面顺序测：

- App 填入服务器地址和 Access Key 后，连接诊断全部通过。
- 点击“开始分析”，状态从连接中进入分析中。
- 多候选招模式下，能看到 1/2/3 候选招、中文招法和箭头。
- 单一最佳招模式下，只请求和显示最佳招。
- 走子后 App 会向服务器推送新 FEN，分析结果随局面刷新。
- 上一步/下一步切换历史局面时，分析结果重新计算。
- 快速出招能使用当前最佳招落子。
- 变招能按候选招顺序切换落子。
- 引擎持红/持黑能自动开始分析并按最佳招落子。
- 关闭分析后，服务端 `/status` 中活跃会话和引擎占用会回落。

## 并发和排队验收

第一轮可以用 2 到 4 个 App 或浏览器 WebSocket 客户端模拟：

- 并发数小于 `MAX_ENGINE_PROCESSES` 时，请求应直接进入分析。
- 并发数超过引擎进程池但未超过队列上限时，App 应收到排队状态。
- 超过 `MAX_ENGINE_QUEUE` 或连接上限时，应收到 `SERVER_BUSY`。
- 客户端断开后，服务端应释放对应会话和引擎租约。

## 记录信息

每次真实服务器验收建议记录：

- 服务器 CPU/内存配置。
- Pikafish 编译架构，例如 `x86-64-avx2`。
- `MAX_ENGINE_PROCESSES`、`MAX_ENGINE_QUEUE`、`Hash`、`Threads`。
- 单用户 NPS、3 用户并发 NPS、排队表现。
- App 版本和 APK 文件名。
