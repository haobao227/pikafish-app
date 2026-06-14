# Web 总后台部署与验收说明

本文档记录 Admin 总后台第一版的本地启动、生产部署思路和上传发布验收流程。

## 本地启动 Server

```powershell
cd D:\js\pikafish_app\server
$env:ADMIN_TOKEN="secret-admin"
npm run dev
```

Server 默认监听 `http://127.0.0.1:8787`。如果端口或配置后续调整，以 `server\.env` 为准。

## 本地启动 Admin

```powershell
cd D:\js\pikafish_app\apps\admin
npm run dev
```

浏览器访问：

```text
http://127.0.0.1:5174
```

登录口令填写本地设置的 `ADMIN_TOKEN`，例如 `secret-admin`。

## 关键环境变量

```env
# 后台管理员口令。线上必须替换成私有密钥，不要使用示例值。
ADMIN_TOKEN=替换成私有后台密钥

# 后台相关数据目录，默认可以使用 data/admin。
ADMIN_DATA_ROOT=data/admin

# 线上棋谱源文件目录，后台上传 CBF 后会落到这里。
ONLINE_RECORD_IMPORT_ROOT=data/online-record-import

# 线上订阅发布目录，App 下载的 catalog 和 pfc 文件来自这里。
ONLINE_RECORD_ROOT=data/online-records

# 服务端对外地址，catalog 中生成下载链接时会使用。
SERVER_BASE_URL=http://127.0.0.1:8787
```

## 开发代理说明

Admin 使用 Vite 开发服务器。本地开发时，前端 `/api` 请求会代理到：

```text
http://127.0.0.1:8787
```

因此调试后台页面时，需要先启动 Server，再启动 Admin。

## 生产部署思路

生产环境建议把 Admin 打包成静态文件，由 Nginx 或 Caddy 托管，同时把 API 和 WebSocket 反向代理到 Node Server。

### 构建 Admin

```powershell
cd D:\js\pikafish_app\apps\admin
npm run build
```

构建结果位于：

```text
D:\js\pikafish_app\apps\admin\dist
```

### 反向代理路径

- `/admin/` 指向 Admin 静态文件。
- `/api/admin/` 指向 Node Server 后台管理接口。
- `/api/records/` 指向 Node Server 线上棋谱订阅接口。
- `/ws` 指向 Node Server WebSocket 引擎分析接口。

### Nginx 方向示例

```nginx
location /admin/ {
    alias /opt/pikafish/apps/admin/dist/;
    try_files $uri $uri/ /admin/index.html;
}

location /api/admin/ {
    proxy_pass http://127.0.0.1:8787/api/admin/;
}

location /api/records/ {
    proxy_pass http://127.0.0.1:8787/api/records/;
}

location /ws {
    proxy_pass http://127.0.0.1:8787/ws;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
}
```

正式部署时还需要补齐 HTTPS、访问日志、错误日志、进程守护和防火墙规则。

## 上传发布验收流程

1. 启动 Server 和 Admin。
2. 打开 `http://127.0.0.1:5174`。
3. 使用 `ADMIN_TOKEN` 登录后台。
4. 进入棋谱管理页面。
5. 创建一个一级分类，例如 `中局-五六炮攻杀技巧`。
6. 上传一个 `.cbf` 棋谱到该分类。
7. 点击发布，确认生成 `.pfc` 和线上目录。
8. 打开 App 的线上订阅入口。
9. 进入对应分类，下载刚发布的棋谱。
10. 在 App 已保存棋谱中打开，检查标题、招法、分支和注释。

## 注意事项

- `ADMIN_TOKEN` 只给后台管理员使用，不能放入 App。
- 第一版权限口子已经在接口层保留，但默认用户拥有全部线上棋谱访问权限。
- App 只下载 `.pfc`，`.cbf` 到 `.pfc` 的转换统一由 Server 完成。
- 如果线上棋谱版本号变高，App 才允许更新本地已下载棋谱。
- 后续后台会继续扩展用户 Key、权限套餐、购买状态、下载统计和服务状态监控。
