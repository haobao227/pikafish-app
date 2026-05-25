# 服务端日志轮转、监控和告警

这份文档用于第一版线上测试：先保证能看见服务是否活着、引擎是否排队、日志不会无限增长。后续如果接入 Prometheus、Grafana 或短信/飞书告警，可以继续复用这里的 `/metrics` 和 `deploy:alert-check`。

## 监控接口

- `/healthz`：公开健康检查，适合反向代理或负载均衡做存活探测。
- `/status`：需要 `x-access-key`，返回 JSON，包含连接数、会话列表和引擎池状态。
- `/metrics`：需要 `x-access-key`，返回 Prometheus 文本格式，适合监控系统采集。

本机查看指标：

```bash
curl -H "x-access-key: $ACCESS_KEY" http://127.0.0.1:8787/metrics
```

如果使用 Nginx/Caddy 对外暴露服务，不建议把 `/status` 和 `/metrics` 直接公开给公网；需要访问时走服务器内网、本机 SSH，或者在反向代理层额外限制 IP。

## 告警脚本

`.env` 里可以配置这些阈值：

```dotenv
# 告警：活跃连接数达到该值时告警
ALERT_ACTIVE_CONNECTIONS_WARN=30
# 告警：活跃引擎数达到该值时告警
ALERT_ENGINE_ACTIVE_WARN=3
# 告警：引擎排队人数达到该值时告警
ALERT_ENGINE_QUEUE_WARN=5
# 告警：引擎拒绝次数达到该值时告警，统计两次检查之间的新增拒绝次数
ALERT_ENGINE_REJECTED_WARN=1
# 告警状态文件，用来保存上一次检查时的累计拒绝次数
ALERT_STATE_FILE=logs/alert-state.json
```

部署或更新代码后先构建一次：

```bash
npm run build
```

手动执行：

```bash
npm run deploy:alert-check
```

返回 JSON 中 `ok: true` 表示当前没有触发阈值；`ok: false` 会列出 `warnings`，脚本退出码为 `2`，方便 cron、systemd timer 或 PM2 自定义脚本判断。

## systemd timer 模板

正式 Linux 服务器推荐使用 systemd timer：

```bash
cd /opt/pikafish_app/server
npm run build
sudo cp deploy/systemd/pikafish-alert-check.service /etc/systemd/system/pikafish-alert-check.service
sudo cp deploy/systemd/pikafish-alert-check.timer /etc/systemd/system/pikafish-alert-check.timer
sudo systemctl daemon-reload
sudo systemctl enable --now pikafish-alert-check.timer
systemctl list-timers --all | grep pikafish
```

查看最近检查结果：

```bash
journalctl -u pikafish-alert-check -n 100 --no-pager
```

## cron 模板

快速测试可以使用 cron.d 模板 `pikafish-alert-check.cron`：

```bash
cd /opt/pikafish_app/server
npm run build
sudo cp deploy/cron/pikafish-alert-check.cron /etc/cron.d/pikafish-alert-check
sudo chmod 0644 /etc/cron.d/pikafish-alert-check
tail -f logs/alert-check.log
```

第一版可以先把 `journalctl` 或 `logs/alert-check.log` 作为人工巡检依据。后续接企业微信、飞书、邮件或短信时，只需要把 `warnings` 非空的结果转发出去。

## PM2 日志轮转

如果用 PM2 托管 Node 服务，建议安装 `pm2-logrotate`：

```bash
pm2 install pm2-logrotate
pm2 set pm2-logrotate:max_size 20M
pm2 set pm2-logrotate:retain 14
pm2 set pm2-logrotate:compress true
pm2 logs pikafish-analysis-server
```

PM2 方案适合快速上线测试。正式 Linux 服务器仍建议配合 systemd 和系统级 logrotate。

## systemd 与 journalctl

查看实时日志：

```bash
journalctl -u pikafish-analysis -f
```

查看最近 100 行：

```bash
journalctl -u pikafish-analysis -n 100 --no-pager
```

可以在 `/etc/systemd/journald.conf` 中限制系统日志占用，例如：

```ini
SystemMaxUse=1G
MaxRetentionSec=14day
```

修改后执行：

```bash
sudo systemctl restart systemd-journald
```

## logrotate 文件日志

如果服务写入 `/opt/pikafish_app/server/logs/*.log`，可以安装仓库里的 logrotate 模板：

```bash
sudo cp deploy/logrotate/pikafish-analysis /etc/logrotate.d/pikafish-analysis
sudo logrotate -d /etc/logrotate.d/pikafish-analysis
```

模板默认保留 14 天、启用压缩，并使用 `copytruncate` 兼容长时间运行的 Node 进程。真实服务器如果使用不同用户、组或目录，需要同步修改模板里的路径和 `create 0640 pikafish pikafish`。
