# 服务进程守护部署说明

这份文档用于把 `server/` 从“手动启动”推进到“服务器上长期运行”。当前阶段先提供三种守护方式模板，真实部署时再把示例路径替换成你的服务器目录。

## 适用选择

- `systemd`：推荐用于 Linux 服务器，最适合长期正式运行。
- `PM2`：适合 Node 服务快速部署，也适合早期测试和日志查看。
- `Windows Task Scheduler`：适合 Windows 服务器或临时测试机，能实现开机启动和失败重启。

无论选择哪种方式，启动前都要先执行：

```bash
npm run deploy:preflight
```

4 核 8G 测试服务器建议先设置 `MAX_ENGINE_PROCESSES=3`，让第 4 个及之后的分析请求进入队列，避免 Pikafish 进程把 CPU 长期打满。

服务启动后都要执行：

```bash
npm run deploy:probe
```

## PM2 部署

在服务器的 `server/` 目录执行：

```bash
npm ci
npm run deploy:preflight
npm install -g pm2
mkdir -p logs
pm2 start deploy/pm2/ecosystem.config.cjs --env production
pm2 startup
pm2 save
pm2 logs pikafish-analysis-server
```

`pm2 startup` 会输出一条带 `sudo` 的系统命令，需要按它的提示再执行一次；执行后再运行 `pm2 save`，才能让 PM2 在服务器重启后自动拉起服务。

联调探测：

```bash
SERVER_BASE_URL=http://127.0.0.1:8787 npm run deploy:probe
```

常用维护命令：

```bash
pm2 status
pm2 restart pikafish-analysis-server
pm2 stop pikafish-analysis-server
pm2 delete pikafish-analysis-server
```

`deploy/pm2/ecosystem.config.cjs` 不写入 `ACCESS_KEY`，私有配置仍然只放在服务器 `.env` 中。

## systemd 部署

示例模板默认服务目录是：

```text
/opt/pikafish_app/server
```

如果你的服务器目录不同，需要修改 `deploy/systemd/pikafish-analysis.service` 中这些字段：

- `User`
- `Group`
- `WorkingDirectory`
- `EnvironmentFile`
- `ExecStart`
- `ReadWritePaths`

部署步骤：

```bash
sudo useradd --system --create-home --shell /usr/sbin/nologin pikafish
sudo mkdir -p /opt/pikafish_app
sudo chown -R pikafish:pikafish /opt/pikafish_app
cd /opt/pikafish_app/server
npm ci
npm run deploy:preflight
sudo cp deploy/systemd/pikafish-analysis.service /etc/systemd/system/pikafish-analysis.service
sudo systemctl daemon-reload
sudo systemctl enable --now pikafish-analysis
sudo systemctl status pikafish-analysis
```

查看日志：

```bash
journalctl -u pikafish-analysis -f
```

联调探测：

```bash
SERVER_BASE_URL=http://127.0.0.1:8787 npm run deploy:probe
```

如果服务启动失败，先看 `systemctl status pikafish-analysis` 和 `journalctl -u pikafish-analysis -n 100`，再检查 `.env` 中的引擎路径、NNUE 路径和 `ACCESS_KEY`。

## systemd timer 告警检查

如果正式服务器使用 Linux + systemd，推荐用 systemd timer 每分钟执行一次基础告警检查。模板默认仍然使用：

```text
/opt/pikafish_app/server
```

部署步骤：

```bash
cd /opt/pikafish_app/server
npm run build
sudo cp deploy/systemd/pikafish-alert-check.service /etc/systemd/system/pikafish-alert-check.service
sudo cp deploy/systemd/pikafish-alert-check.timer /etc/systemd/system/pikafish-alert-check.timer
sudo systemctl daemon-reload
sudo systemctl enable --now pikafish-alert-check.timer
systemctl list-timers --all | grep pikafish
```

查看告警检查日志：

```bash
journalctl -u pikafish-alert-check -n 100 --no-pager
```

停用定时检查：

```bash
sudo systemctl disable --now pikafish-alert-check.timer
```

## cron 告警检查

如果只想快速测试，也可以使用 cron.d 模板：

```bash
cd /opt/pikafish_app/server
npm run build
sudo cp deploy/cron/pikafish-alert-check.cron /etc/cron.d/pikafish-alert-check
sudo chmod 0644 /etc/cron.d/pikafish-alert-check
tail -f logs/alert-check.log
```

cron 模板使用 `/usr/bin/flock` 防止上一次检查还没结束时重复启动。真实服务器如果用户、目录或 npm 路径不同，需要同步修改 `deploy/cron/pikafish-alert-check.cron`。

## Windows Task Scheduler 部署

在管理员 PowerShell 中进入 `server/` 目录：

```powershell
npm ci
npm run deploy:preflight
.\deploy\windows\register-scheduled-task.ps1
Start-ScheduledTask -TaskName PikafishAnalysisServer
Get-ScheduledTask -TaskName PikafishAnalysisServer
```

联调探测：

```powershell
$env:SERVER_BASE_URL = "http://127.0.0.1:8787"
npm run deploy:probe
```

删除计划任务：

```powershell
Unregister-ScheduledTask -TaskName PikafishAnalysisServer -Confirm:$false
```

Windows 方案适合早期测试。正式公网服务更建议使用 Linux + systemd，后续再接反向代理、HTTPS/WSS、日志轮转和监控告警。

## 对外访问

当前服务默认监听 `PORT=8787`。如果直接开放端口，需要在云服务器安全组和系统防火墙中放行该端口。

后续正式环境建议使用反向代理：

```text
App -> wss://你的域名 -> Nginx/Caddy -> http://127.0.0.1:8787
```

这部分见 [HTTPS/WSS 反向代理部署说明](reverse-proxy-wss.md)。

日志轮转、`/metrics` 监控和 `deploy:alert-check` 告警脚本见 [服务端日志轮转、监控和告警](monitoring-alerting.md)。
