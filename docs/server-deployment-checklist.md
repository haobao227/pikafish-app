# 服务端部署与联调检查清单

这份清单用于把 Pikafish 分析服务部署到测试服务器后，快速确认配置、引擎文件和对外链路是否正常。

## 1. 准备文件

在服务器上的 `server/` 目录准备：

- `runtime/pikafish/pikafish-avx2.exe` 或服务器系统对应的 Pikafish 可执行文件
- `runtime/pikafish/pikafish.nnue`
- `.env`

Linux 服务器不能运行 Windows `.exe`，需要放 Linux 编译产物；Windows 服务器可以继续使用 `.exe`。

## 2. 核心环境变量

`.env` 至少需要确认：

```dotenv
PORT=8787
HOST=127.0.0.1
ACCESS_KEY=替换成私有密钥
PIKAFISH_BIN=/absolute/path/to/pikafish
PIKAFISH_WORKDIR=/absolute/path/to/pikafish-folder
PIKAFISH_EVALFILE=/absolute/path/to/pikafish.nnue
ENGINE_THREADS=1
ENGINE_HASH_MB=64
ANALYSIS_UPDATE_MS=300
MAX_WS_CONNECTIONS=32
WS_RATE_LIMIT_MAX_MESSAGES=120
WS_RATE_LIMIT_WINDOW_MS=10000
MAX_ENGINE_PROCESSES=3
MAX_ENGINE_QUEUE=20
ENGINE_QUEUE_TIMEOUT_MS=15000
ALERT_ACTIVE_CONNECTIONS_WARN=30
ALERT_ENGINE_ACTIVE_WARN=3
ALERT_ENGINE_QUEUE_WARN=5
ALERT_ENGINE_REJECTED_WARN=1
ALERT_STATE_FILE=logs/alert-state.json
SERVER_BASE_URL=http://127.0.0.1:8787
PROBE_TIMEOUT_MS=5000
```

`ACCESS_KEY` 要和 App 设置页里的 Access Key 一致。

## 3. 启动前预检

在 `server/` 目录执行：

```bash
npm run deploy:preflight
```

这个命令会先构建，再检查：

- Pikafish 可执行文件是否存在且可读
- Pikafish 工作目录是否存在且可读
- NNUE 权重文件是否存在且可读
- 连接上限和限流配置是否加载
- 引擎并发上限、排队上限和排队超时是否加载
- 生产环境下 Access Key 是否不是默认值

预检失败时先修 `.env` 或文件路径，不要直接启动服务。

## 4. 启动服务

```bash
npm run build
npm start
```

服务启动后应看到监听端口日志。默认 WebSocket 地址是：

```text
ws://服务器IP:8787
```

如果要在真实服务器上长期运行，不建议只靠手动 `npm start`。请按 [服务进程守护部署说明](deployment/process-supervision.md) 选择 `PM2`、`systemd` 或 `Windows Task Scheduler`。

## 5. 运行联调探测

本机探测：

```bash
npm run deploy:probe
```

探测远程服务器：

```bash
SERVER_BASE_URL=http://服务器IP:8787 npm run deploy:probe
```

探测内容：

- `GET /healthz`
- `GET /status`，使用 `x-access-key`
- WebSocket 连接并发送 `hello`

返回 JSON 中 `ok: true` 表示基础服务链路正常。

## 6. App 连接

Android 模拟器连接本机服务时使用：

```text
ws://10.0.2.2:8787
```

真机连接测试服务器时使用：

```text
ws://服务器IP:8787
```

如果后续加 HTTPS/WSS，App 里服务器地址要改成 `wss://域名`。

HTTPS/WSS 反向代理配置见 [HTTPS/WSS 反向代理部署说明](deployment/reverse-proxy-wss.md)。

## 7. 常见问题

- `/healthz` 正常但 `/status` 401：Access Key 不一致。
- WebSocket `Unauthorized websocket client`：App 设置页的 Access Key 不一致。
- 预检提示 Pikafish 文件不存在：检查 `.env` 里的绝对路径。
- Linux 上启动 Windows `.exe` 失败：需要提供 Linux 版 Pikafish 二进制。
- 用户多时提示 `Server is busy`：提高 `MAX_WS_CONNECTIONS` 或增加服务器/引擎池能力。

## 8. 监控与告警

告警检查：

```bash
npm run deploy:alert-check
```

监控指标：

```bash
curl -H "x-access-key: $ACCESS_KEY" http://127.0.0.1:8787/metrics
```

日志轮转和监控说明见 [服务端日志轮转、监控和告警](deployment/monitoring-alerting.md)。

定时告警推荐二选一：

- Linux 正式服：安装 `deploy/systemd/pikafish-alert-check.timer` 和 `deploy/systemd/pikafish-alert-check.service`。
- 快速测试：安装 `deploy/cron/pikafish-alert-check.cron` 到 `/etc/cron.d/pikafish-alert-check`。
