# HTTPS/WSS 反向代理部署说明

这份文档用于把 App 连接地址从测试期的 `ws://服务器IP:8787` 升级为正式环境的 `wss://your-domain.example.com`。Node 服务仍然跑在本机 `127.0.0.1:8787`，公网入口交给 Nginx 或 Caddy。

## 目标链路

```text
App -> wss://your-domain.example.com -> Nginx/Caddy -> http://127.0.0.1:8787 -> Pikafish server
```

这样做有几个好处：

- App 使用 HTTPS/WSS，后续更适合正式发布。
- Node 服务不直接暴露公网端口，安全边界更清楚。
- TLS 证书、域名、压缩、日志都放在反向代理层处理。

## 前置条件

- DNS：域名 `your-domain.example.com` 的 A 记录指向服务器公网 IP。
- 防火墙/安全组：放行 `80/443`，生产环境不直接开放 `8787`。
- 服务进程：先按 [服务进程守护部署说明](process-supervision.md) 用 `systemd` 或 `PM2` 拉起 Node 服务。
- Node `.env`：反向代理部署时建议设置 `HOST=127.0.0.1` 和 `PORT=8787`。

示例：

```dotenv
NODE_ENV=production
HOST=127.0.0.1
PORT=8787
ACCESS_KEY=替换成私有密钥
```

## Nginx 方案

模板文件：

```text
server/deploy/nginx/pikafish-analysis.conf
```

部署步骤：

```bash
sudo certbot certonly --nginx -d your-domain.example.com
sudo cp server/deploy/nginx/pikafish-analysis.conf /etc/nginx/conf.d/pikafish-analysis.conf
sudo nginx -t
sudo systemctl reload nginx
```

如果证书已经存在，可以跳过 `certbot certonly`。如果你更希望让 Certbot 自动改 Nginx 配置，也可以使用：

```bash
sudo certbot --nginx -d your-domain.example.com
sudo nginx -t
sudo systemctl reload nginx
```

模板里这几处必须替换：

- `your-domain.example.com`
- `/etc/letsencrypt/live/your-domain.example.com/fullchain.pem`
- `/etc/letsencrypt/live/your-domain.example.com/privkey.pem`

Nginx 的 WebSocket 关键配置是：

```nginx
proxy_http_version 1.1;
proxy_set_header Upgrade $http_upgrade;
proxy_set_header Connection $connection_upgrade;
```

## Caddy 方案

模板文件：

```text
server/deploy/caddy/Caddyfile
```

Caddy 会自动申请和续期 HTTPS 证书，早期部署更省心：

```bash
sudo cp server/deploy/caddy/Caddyfile /etc/caddy/Caddyfile
sudo caddy validate --config /etc/caddy/Caddyfile
sudo systemctl reload caddy
```

模板里需要替换：

- `your-domain.example.com`

Caddy 的 `reverse_proxy 127.0.0.1:8787` 会自动处理 WebSocket 升级。

## 联调探测

反向代理 reload 后，在服务器上执行：

```bash
SERVER_BASE_URL=https://your-domain.example.com npm run deploy:probe
```

探测通过后，App 设置页改成：

```text
wss://your-domain.example.com
```

Access Key 保持和服务器 `.env` 中的 `ACCESS_KEY` 一致。

## 常见问题

- `https://域名/healthz` 不通：先检查 DNS、80/443 安全组、防火墙和 Nginx/Caddy 状态。
- `/healthz` 通但 WebSocket 失败：检查 Nginx 是否包含 `Upgrade` 和 `Connection` 头。
- `401 Unauthorized`：App 设置页 Access Key 和服务器 `.env` 不一致。
- 证书签发失败：确认域名已经解析到服务器，并且 80 端口可从公网访问。
- 反代正常但直连 `8787` 仍能从公网访问：关闭安全组里的 8787，或设置 `HOST=127.0.0.1` 后重启 Node 服务。
