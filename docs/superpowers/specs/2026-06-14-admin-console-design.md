# 阶段 4：Web 总后台设计

日期：2026-06-14  
状态：待用户确认  
关联总览：[项目总览与阶段 4 交接文档](../../project-context.md)

## 1. 背景

项目目前已经完成 App 端分析、棋谱保存、线上订阅下载、服务端 `.cbf -> .pfc` 转换和发布能力。当前线上棋谱内容的维护方式仍偏开发者流程：

```text
把 .cbf 放到 server/data/online-record-import/sources
-> 维护 categories.json
-> 执行 npm run records:import
-> 生成 catalog.json 和 pfc 文件
-> App 通过订阅接口下载
```

阶段 4 要把这套流程升级成 Web 总后台。这个后台不是单纯的“上传棋谱工具”，而是后续整个 App 的运营后台，未来还要继续承载用户 Key、权限、购买状态、数据统计、公告、版本提示等能力。

## 2. 目标

阶段 4 第一轮目标：

1. 新增一个 Web 总后台项目。
2. 新增服务端后台管理 API。
3. 后台使用独立管理员 Token 登录，不复用 App 的 `ACCESS_KEY`。
4. 后台可以查看、创建、重命名、排序、删除一级棋谱分类。
5. 后台可以向指定分类上传 `.cbf` 棋谱。
6. 后台可以触发服务端转换和发布，让 App 订阅接口读取最新 `.pfc`。
7. 后台可以查看转换结果、错误信息、版本、大小、更新时间、checksum。
8. 后台预留用户 Key、权限、数据统计入口，但第一轮不实现完整业务。
9. 所有新增能力保留自动化测试和基本部署说明。

## 3. 非目标

阶段 4 第一轮不做：

- 不做完整用户账号系统。
- 不做支付、订单、套餐购买。
- 不做真实 RBAC 角色权限。
- 不做多级分类。
- 不做 App 端 `.cbf` 解析。
- 不改现有 App 订阅接口协议。
- 不强制引入数据库。
- 不做复杂数据大屏。
- 不做后台 UI 视觉精修。

这些能力可以在后台骨架稳定后逐步加。

## 4. 方案比较

### 方案 A：React + Vite 后台，Server 文件存储管理 API

结构：

```text
apps/admin
server/src/admin
server/data/online-record-import
server/data/online-records
server/data/admin
```

优点：

- 实现快，和现有 Node 服务端自然衔接。
- 不影响 Flutter App。
- 复用当前 `.cbf -> .pfc` 转换和发布逻辑。
- 后续接用户 Key、权限、统计时可以继续扩展。
- 不需要第一版就引入数据库，部署成本低。

缺点：

- 文件存储并发能力有限。
- 后续数据量大时需要迁移到数据库。

### 方案 B：先只做 Server 后台 API，不做 Web 页面

优点：

- 代码量最少。
- 先把接口打稳。

缺点：

- 实际运营仍然不方便。
- 你需要用 Postman 或脚本上传和管理，体验不符合“总后台”目标。

### 方案 C：直接上数据库和完整后台系统

优点：

- 长期扩展能力强。
- 用户、权限、订单、统计更标准。

缺点：

- 阶段 4 第一轮成本过高。
- 线上棋谱功能还在打磨期，过早上复杂系统会拖慢迭代。

推荐采用方案 A。第一轮用文件存储把后台闭环跑通，后台 API 和前端页面都按可迁移到数据库的边界设计。

## 5. 总体架构

```text
Admin Web
  |
  | HTTP + x-admin-token
  v
Server Admin API
  |
  +-- Admin Auth
  +-- Record Admin Service
  |     +-- categories.json 读写
  |     +-- .cbf 上传到 sources
  |     +-- 调用 onlineRecordPublisher
  |     +-- 读取 catalog.json / import-state.json
  |
  +-- Future User Key Service
  +-- Future Entitlement Service
  +-- Future Metrics Service
  |
  v
server/data/
  online-record-import/
  online-records/
  admin/

App
  |
  | 仍然使用现有 /api/records/*
  v
Server Public Record API
```

关键原则：

- App 继续只访问现有公开订阅 API。
- 后台访问新的管理 API。
- 管理 API 必须使用 `ADMIN_TOKEN`。
- 管理 API 不使用 App 的 `ACCESS_KEY`。
- 后台不直接写 App 本地数据。
- 后台不绕开服务端发布器直接拼 `catalog.json`。

## 6. 技术栈

### 后台前端

位置：

```text
apps/admin
```

建议技术：

- React
- Vite
- TypeScript
- 原生 CSS 或 CSS Modules
- 浏览器 `fetch`

第一轮不强依赖大型 UI 库，避免后台骨架还没稳定就被样式框架绑住。UI 风格按管理后台处理：信息密度适中、按钮位置固定、表格清楚、状态明确。

### 服务端

位置：

```text
server/src/admin
```

沿用：

- Node.js
- TypeScript
- 原生 `http` 路由风格
- Zod 校验
- Vitest 测试
- 现有 `onlineRecordPublisher`

上传 `.cbf` 第一轮使用 JSON + Base64：

```json
{
  "fileName": "五六炮.cbf",
  "contentBase64": "..."
}
```

理由：

- 当前服务端没有 multipart 依赖。
- `.cbf` 文件通常不大。
- 实现简单，可测试性好。
- 后续如需批量大文件上传，再切换 multipart。

第一轮限制单文件大小为 5 MB。

## 7. 后台页面设计

### 7.1 登录页

功能：

- 输入管理员 Token。
- 点击登录后调用 `GET /api/admin/me`。
- 成功后把 Token 保存到 `localStorage`。
- 失败显示明确错误。

第一轮不做用户名密码。

### 7.2 后台首页

展示：

- 服务端状态。
- 当前线上分类数量。
- 当前线上棋谱数量。
- 最近一次发布结果。
- 快捷入口：棋谱管理、用户 Key、权限设置、系统状态。

用户 Key、权限设置第一轮可以显示为“预留入口”，但页面路由和导航位置先固定。

### 7.3 棋谱管理页

布局：

```text
左侧：分类列表
右侧：当前分类下棋谱列表和上传/发布操作
```

分类列表：

- 分类名称。
- 棋谱数量。
- 是否锁定。
- 排序值。
- 操作：新增、重命名、删除、上移/下移。

棋谱列表：

- 标题。
- 文件名。
- 版本。
- 大小。
- checksum 前 8 位。
- 更新时间。
- 权限状态。
- 操作：删除源文件、重新发布。

上传区域：

- 选择 `.cbf` 文件。
- 显示文件名和大小。
- 点击上传。
- 上传成功后提示“源文件已保存，需发布后 App 才能看到”。

发布区域：

- 点击“发布线上棋谱”。
- 服务端执行转换。
- 成功后显示分类数、成功数、失败数。
- 失败时显示文件名、错误原因、move index、CBF value。

### 7.4 用户 Key 管理预留页

第一轮只做入口说明，不实现业务。

后续功能：

- 生成 Key。
- 设置备注。
- 启用/禁用。
- 设置过期时间。
- 绑定用户或设备。
- 查看最近使用时间。

### 7.5 权限设置预留页

第一轮只做入口说明，不实现业务。

后续功能：

- 创建权限包。
- 把分类或棋谱绑定到权限包。
- 给用户或 Key 授权。
- 购买状态接入。

## 8. 服务端数据设计

### 8.1 继续复用导入源目录

```text
server/data/online-record-import/
  categories.json
  sources/
    中局-五六炮攻杀技巧/
      五六炮之车八进五.cbf
```

后台分类管理本质上维护 `categories.json`。

后台上传棋谱本质上写入：

```text
server/data/online-record-import/sources/<sourceDir>/<fileName>.cbf
```

### 8.2 继续复用发布目录

```text
server/data/online-records/
  catalog.json
  import-state.json
  original/
  pfc/
```

发布后 App 仍然读取这里。

### 8.3 新增后台状态目录

```text
server/data/admin/
  last-import-result.json
  audit-log.jsonl
```

`last-import-result.json` 记录最近一次发布结果，供后台首页展示。

`audit-log.jsonl` 记录后台操作：

```json
{"time":"2026-06-14T12:00:00.000+08:00","action":"record.upload","target":"cat-midgame/五六炮.cbf","ok":true}
```

第一轮只记录关键操作，不做复杂查询。

### 8.4 后续用户与权限数据

后续可以新增：

```text
server/data/admin/access-keys.json
server/data/admin/users.json
server/data/admin/entitlements.json
server/data/admin/purchases.json
```

第一轮不实现这些文件，但后台导航和文档要保留扩展方向。

## 9. 管理 API 设计

所有后台 API 前缀：

```text
/api/admin
```

认证方式：

```text
x-admin-token: <ADMIN_TOKEN>
```

### 9.1 管理员认证

```text
GET /api/admin/me
```

成功：

```json
{
  "ok": true,
  "admin": {
    "name": "admin"
  }
}
```

失败：

```json
{
  "ok": false,
  "code": "ADMIN_UNAUTHORIZED",
  "message": "管理员 Token 无效"
}
```

### 9.2 后台总览

```text
GET /api/admin/overview
```

返回：

```json
{
  "ok": true,
  "summary": {
    "categoryCount": 3,
    "recordCount": 28,
    "publishedAt": "2026-06-14T12:00:00.000+08:00",
    "lastImport": {
      "successCount": 28,
      "failureCount": 0
    }
  }
}
```

### 9.3 分类列表

```text
GET /api/admin/records/categories
```

返回：

```json
{
  "ok": true,
  "categories": [
    {
      "id": "cat-midgame-wuliupao",
      "title": "中局-五六炮攻杀技巧",
      "sourceDir": "中局-五六炮攻杀技巧",
      "sortOrder": 10,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false,
      "sourceRecordCount": 2,
      "publishedRecordCount": 2
    }
  ]
}
```

### 9.4 创建分类

```text
POST /api/admin/records/categories
```

请求：

```json
{
  "title": "中局-顺炮专题",
  "sourceDir": "中局-顺炮专题",
  "sortOrder": 20,
  "accessTier": "free",
  "entitlementKey": null,
  "locked": false
}
```

规则：

- `id` 由服务端生成。
- `sourceDir` 不能包含 `..`，不能是绝对路径。
- 如果 `sourceDir` 已存在，返回错误。
- 创建分类时同步创建 `sources/<sourceDir>` 目录。

### 9.5 修改分类

```text
PATCH /api/admin/records/categories/:categoryId
```

允许修改：

- `title`
- `sortOrder`
- `accessTier`
- `entitlementKey`
- `locked`

第一轮不允许直接修改 `sourceDir`，避免移动目录导致 recordId 大量变化。

### 9.6 删除分类

```text
DELETE /api/admin/records/categories/:categoryId
```

规则：

- 如果分类下还有 `.cbf` 源文件，默认禁止删除。
- 返回错误提示用户先删除分类内棋谱。
- 后续可以增加强制删除。

### 9.7 分类下源棋谱列表

```text
GET /api/admin/records/categories/:categoryId/sources
```

返回：

```json
{
  "ok": true,
  "records": [
    {
      "recordId": "rec-midgame-wuliupao-abc12345",
      "title": "五六炮之车八进五",
      "sourceFileName": "五六炮之车八进五.cbf",
      "publishedFileName": "五六炮之车八进五.pfc",
      "version": 2,
      "checksum": "sha256:xxx",
      "sizeBytes": 75550,
      "updatedAt": "2026-06-14T12:00:00.000+08:00",
      "published": true
    }
  ]
}
```

### 9.8 上传 CBF

```text
POST /api/admin/records/categories/:categoryId/uploads
```

请求：

```json
{
  "fileName": "五六炮之车八进五.cbf",
  "contentBase64": "..."
}
```

规则：

- 文件名必须以 `.cbf` 结尾。
- 单文件最大 5 MB。
- 同名文件存在时，默认覆盖源文件。
- 覆盖后不会立即影响 App，必须发布后才生效。
- 保存成功后记录 audit log。

返回：

```json
{
  "ok": true,
  "source": {
    "fileName": "五六炮之车八进五.cbf",
    "sizeBytes": 7914
  }
}
```

### 9.9 删除源棋谱

```text
DELETE /api/admin/records/sources/:recordId
```

规则：

- 根据 `import-state.json` 或当前扫描结果找到源文件。
- 删除源 `.cbf`。
- 不立即删除 App 已下载的本地副本。
- 下一次发布后从线上 `catalog.json` 移除。

### 9.10 发布线上棋谱

```text
POST /api/admin/records/publish
```

行为：

- 调用现有 `publishOnlineRecords`。
- 成功时更新 `catalog.json`、`import-state.json`、`pfc`、`original`。
- 写入 `last-import-result.json`。
- 写入 audit log。

返回：

```json
{
  "ok": true,
  "result": {
    "categoryCount": 3,
    "successCount": 28,
    "failureCount": 0,
    "failures": []
  }
}
```

失败时：

```json
{
  "ok": false,
  "code": "RECORD_PUBLISH_FAILED",
  "message": "部分棋谱转换失败，线上发布目录未被覆盖",
  "details": {
    "failures": [
      {
        "sourcePath": "sources/中局/错误棋谱.cbf",
        "message": "moveIndex=12 value=77-57 source square is empty"
      }
    ]
  }
}
```

## 10. 错误格式

后台 API 统一使用：

```json
{
  "ok": false,
  "code": "ERROR_CODE",
  "message": "中文错误说明",
  "details": {}
}
```

常见错误码：

- `ADMIN_UNAUTHORIZED`：管理员 Token 错误。
- `ADMIN_BAD_REQUEST`：请求格式错误。
- `ADMIN_NOT_FOUND`：资源不存在。
- `ADMIN_CONFLICT`：分类目录或文件冲突。
- `ADMIN_FILE_TOO_LARGE`：文件超过大小限制。
- `ADMIN_INVALID_CBF`：CBF 解析失败。
- `RECORD_PUBLISH_FAILED`：发布失败，旧线上目录保持不变。

## 11. 安全设计

第一轮使用简单但清晰的安全边界：

- 新增环境变量 `ADMIN_TOKEN`。
- 生产环境必须设置非默认 `ADMIN_TOKEN`。
- 后台 API 必须校验 `x-admin-token`。
- App 的 `ACCESS_KEY` 不能访问后台 API。
- 后台前端只把 Token 存在浏览器 `localStorage`。
- 不把 Token 写进仓库。
- 后台 API 默认只服务同一个 Server，不单独部署到第三方。

后续真实账号系统上线后：

- `ADMIN_TOKEN` 可以退化为初始化管理员密钥。
- 后台登录改为账号密码。
- 操作日志记录管理员 ID。
- 用户 Key、权限、套餐接入数据库。

## 12. 文件边界

第一轮建议新增：

```text
server/src/admin/
  adminAuth.ts
  adminResponse.ts
  adminRoutes.ts
  adminAuditLog.ts
  overview/
    adminOverviewService.ts
  records/
    recordAdminRoutes.ts
    recordAdminService.ts
    recordSourceRepository.ts

server/tests/admin/
  adminAuth.test.ts
  adminRoutes.test.ts
  recordAdminService.test.ts

apps/admin/
  package.json
  index.html
  src/
    main.tsx
    App.tsx
    api/adminApi.ts
    auth/adminAuth.ts
    pages/LoginPage.tsx
    pages/DashboardPage.tsx
    pages/RecordsPage.tsx
    pages/PlaceholderPage.tsx
    components/AdminLayout.tsx
    styles.css
```

现有文件可能修改：

```text
server/src/config/env.ts
server/src/index.ts
server/package.json
docs/project-context.md
plan.md
```

## 13. 测试策略

### 13.1 Server 测试

需要覆盖：

- 无 `x-admin-token` 时后台 API 返回 `ADMIN_UNAUTHORIZED`。
- 错误 `x-admin-token` 时后台 API 返回 `ADMIN_UNAUTHORIZED`。
- 正确 Token 可以访问 `/api/admin/me`。
- 创建分类会写入 `categories.json`。
- 非法 `sourceDir` 被拒绝。
- 上传 `.cbf` 会写入对应分类源目录。
- 非 `.cbf` 文件被拒绝。
- 超大文件被拒绝。
- 发布接口调用现有发布器并返回结果。
- 发布失败时旧 `catalog.json` 不被破坏。

命令：

```powershell
cd D:\js\pikafish_app\server
npm run typecheck
npm test
npm run build
```

### 13.2 Admin 前端测试

第一轮至少保证：

- TypeScript 构建通过。
- 登录页能保存 Token。
- 分类列表能展示 API 返回结果。
- 上传页面能把文件转成 Base64 并提交。
- 发布结果成功/失败都能显示。

命令：

```powershell
cd D:\js\pikafish_app\apps\admin
npm install
npm run build
```

如果第一轮加入 Vitest，则运行：

```powershell
npm test
```

### 13.3 端到端手测

流程：

1. 启动 Server。
2. 启动 Admin Web。
3. 输入 `ADMIN_TOKEN` 登录。
4. 创建分类。
5. 上传 `.cbf`。
6. 点击发布。
7. 打开 App 的线上订阅。
8. 下载新棋谱。
9. 在 App 的“已保存”中打开。
10. 确认标题、招法、分支、注释正常。

## 14. 部署设计

第一轮推荐：

- Server 继续部署为 Node 服务。
- Admin 前端构建为静态文件。
- 生产环境由 Nginx/Caddy 托管 Admin 静态文件。
- Admin 调用同域 `/api/admin/*`。
- App 调用现有 `/api/records/*` 和 WebSocket。

后续也可以让 Node 直接托管 Admin 静态文件，但第一轮不强制。

建议线上路径：

```text
https://你的域名/admin/
https://你的域名/api/admin/*
https://你的域名/api/records/*
wss://你的域名/ws
```

反向代理需要保证：

- `/admin/` 指向 Admin 静态文件。
- `/api/admin/` 指向 Node Server。
- `/api/records/` 指向 Node Server。
- WebSocket 继续支持 Upgrade。

## 15. 阶段 4 第一轮验收标准

满足以下条件视为阶段 4 第一轮完成：

1. 可以打开后台登录页。
2. 正确 Token 能进入后台，错误 Token 被拒绝。
3. 后台可以新增一级分类。
4. 后台可以上传 `.cbf` 到分类。
5. 后台可以点击发布并看到结果。
6. 服务端生成新的 `.pfc` 和 `catalog.json`。
7. App 线上订阅能看到并下载后台发布的棋谱。
8. 下载后的棋谱能打开，主线、分支、注释存在。
9. Server 测试、构建通过。
10. Admin 前端构建通过。
11. 文档说明如何本地启动、如何上传、如何发布。

## 16. 后续扩展方向

阶段 4 第一轮完成后，可以继续拆出以下小阶段：

### 4.2 用户 Key 管理

- 创建 Key。
- 禁用 Key。
- 设置过期时间。
- 备注用户来源。
- 查看最近使用时间。
- Server WebSocket 和 HTTP 订阅接口从单一 `ACCESS_KEY` 升级为多 Key 校验。

### 4.3 权限与订阅

- 创建权限包。
- 分类/棋谱绑定权限包。
- Key 或用户绑定权限包。
- App 订阅接口根据权限返回可见/锁定状态。

### 4.4 数据统计

- 棋谱下载次数。
- 分类访问次数。
- 引擎调用次数。
- 活跃 Key 数量。
- 服务端排队和拒绝统计。

### 4.5 后台体验增强

- 批量上传。
- 上传前预解析。
- 发布前预览。
- 搜索、筛选、排序。
- 操作日志查询。
- 发布回滚。

## 17. 决策结论

阶段 4 第一轮采用：

```text
React + Vite + TypeScript 后台
Node.js Admin API
文件存储
复用现有 CBF 转 PFC 发布器
Admin Token 简单认证
```

这个选择可以最快把“后台上传 CBF -> 服务端转换发布 -> App 下载”跑通，同时不会堵死后续用户 Key、权限、购买、统计这些总后台能力。
