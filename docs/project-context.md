# Pikafish App 项目总览与阶段 4 交接文档

更新时间：2026-06-14  
适用范围：Flutter App、Node.js 服务端、后续 Web 总后台

这份文档用于跨会话交接。新的开发会话拿到本文后，应能快速理解项目结构、核心数据格式、App/Server/后台职责、常用测试命令、已完成阶段和未完成阶段。

## 1. 项目目标

本项目是一个面向 Android/iOS 的象棋分析 App。第一版重点是跑通核心分析链路：

```text
用户在 App 中摆局/走棋
-> App 生成当前 FEN
-> 分析来源可选：线上引擎或本地引擎
-> Pikafish 计算候选招
-> App 显示中文招法、评分、深度、耗时、NPS、箭头和棋谱导航
```

当前已经具备：

- Android 端 Flutter App。
- Node.js + TypeScript 线上分析服务。
- Pikafish UCI 引擎进程池、排队、限流和监控。
- Android 本地 Pikafish 引擎分析。
- 线上订阅棋谱下载。
- 服务端 `.cbf -> .pfc` 棋谱转换和发布。

阶段 4 开始后，项目会新增一个 Web 总后台。这个后台不只是上传棋谱，它会逐步承载：

- 线上棋谱分类、上传、转换、发布。
- 用户 Key 生成和管理。
- 用户权限、购买状态、订阅状态管理。
- 后续数据统计、下载统计、引擎使用统计。
- 后续运营配置，例如公告、版本提示、课程/棋谱包管理。

## 2. 仓库结构

仓库根目录：

```text
D:\js\pikafish_app
```

主要目录：

```text
apps/
  mobile/                         Flutter App
    lib/
      app/                         App 入口、主界面编排
      core/                        通用协议、存储等基础能力
      features/
        analysis/                  分析状态、线上/本地分析客户端、本地引擎运行
        board/                     棋盘、FEN、走子规则、局面编辑
        diagnostics/               连接诊断、本地引擎诊断
        engine_play/               引擎设置、线上/本地引擎切换
        game_record/               棋谱、PFC、导航、线上订阅下载
        positions/                 局面收藏/保存
        settings/                  App 设置、本地缓存
    test/                          Flutter 单元测试和 Widget 测试
    assets/
      themes/                      App 内置棋盘/棋子主题
      engine/                      Android 本地引擎和 NNUE 资源

server/                            Node.js + TypeScript 服务端
  src/
    config/                        环境变量读取和校验
    deploy/                        部署预检查、探测、告警脚本
    engine/                        引擎进程池和租约
    gateway/                       WebSocket 接入层、限流
    http/                          HTTP 路由：状态、线上棋谱订阅
    monitoring/                    metrics 指标
    protocol/                      WebSocket 协议和校验
    records/                       线上棋谱目录、导入、发布
    sessions/                      单连接分析会话
    uci/                           UCI 解析、中文招法、分析聚合
    utils/                         日志等通用工具
    xiangqi/                       服务端象棋 FEN 和走子工具
  tests/                           Vitest 测试
  data/
    online-record-import/          人工维护的 CBF 导入源目录
    online-records/                App 订阅接口读取的发布目录
  runtime/
    pikafish/                      Windows 测试用 Pikafish exe/nnue，不提交私密配置

docs/
  deployment/                      部署、监控、反向代理、真机验收文档
  superpowers/
    specs/                         已确认设计文档
    plans/                         已确认实现计划
  project-context.md               本文

assets/                            早期素材目录，当前 App 主要使用 apps/mobile/assets
```

阶段 4 建议新增：

```text
apps/
  admin/                           Web 总后台，建议使用 React + Vite + TypeScript

server/src/admin/                  后台管理 API，可按功能继续拆分
server/src/admin/auth/             管理员认证、Admin Token
server/src/admin/records/          棋谱分类、上传、发布、转换状态
server/src/admin/users/            后续用户和 Key 管理
server/src/admin/entitlements/     后续权限和购买状态
```

## 3. App 职责

App 是用户侧产品，重点是“看棋、算棋、存棋谱、下载订阅棋谱”。它不应该承担服务端导入、权限判定、CBF 解析等后台职责。

当前 App 主要职责：

- 显示棋盘、棋子、主题、选中框、箭头。
- 支持点击走棋、上一步/下一步、变招、快速出招、翻转棋盘。
- 支持局面编辑：恢复起始局面、清空棋盘、粘贴局面、选择行棋方、保存/取消。
- 支持 FEN/局面文本粘贴和基础合法性校验。
- 支持线上引擎和本地引擎切换。
- 支持多候选招 1-3 条配置。
- 支持中文招法显示，并保留 UCI 调试字段。
- 支持棋谱导航、分支招法、注释编辑、播放/暂停、跳到开头/结尾。
- 支持复制局面、复制棋谱、粘贴局面/棋谱。
- 支持已保存棋谱、历史记录、重命名、删除。
- 支持线上订阅分类、棋谱列表、下载、更新提示。

App 不做：

- 不解析 `.cbf`。
- 不管理服务端分类。
- 不判断真实购买权限。
- 不管理用户 Key 的生成和吊销。
- 不做后台数据统计。

## 4. Server 职责

Server 是计算和线上订阅的服务端。它负责 App 不能也不该直接做的事情。

当前 Server 主要职责：

- WebSocket 分析服务：
  - `hello` access key 校验。
  - 接收 App 的 FEN、分析开关、MultiPV 配置。
  - 管理分析会话生命周期。
  - 调用 Pikafish UCI 引擎。
  - 聚合 `info`/`bestmove`，返回深度、分数、耗时、NPS、PV、中文招法。

- 引擎进程管理：
  - `EnginePool` 控制最大并发进程数。
  - 超出并发后进入队列。
  - 队列满或超时返回服务端忙。
  - 支持 `ENGINE_THREADS`、`ENGINE_HASH_MB`、`MAX_ENGINE_PROCESSES` 等配置。

- HTTP 状态和监控：
  - `/healthz` 健康检查。
  - `/status` 服务状态，需要 access key。
  - `/metrics` Prometheus 文本指标，需要 access key。

- 线上棋谱订阅：
  - `/api/records/categories` 返回一级分类。
  - `/api/records/categories/:categoryId/records` 返回分类下棋谱。
  - `/api/records/records/:recordId/download` 下载 `.pfc`。

- 棋谱内容来源：
  - 从 `server/data/online-record-import/sources` 扫描 `.cbf`。
  - 读取 `categories.json`。
  - 转换为 App 可读 `.pfc`。
  - 生成 `server/data/online-records/catalog.json`。
  - 维护 `import-state.json`，控制版本和 checksum。

Server 后续阶段 4 需要新增：

- 后台管理 API。
- `.cbf` 上传 API。
- 分类管理 API。
- 重新转换/发布 API。
- 后台认证和权限保护。
- 用户 Key 管理 API。
- 权限配置 API。

## 5. Web 总后台职责

Web 总后台是运营和管理入口。它不是 App 的普通用户页面，也不是只给棋谱上传用的小工具。

阶段 4 第一版建议先做：

- 管理员登录或 Admin Token 校验。
- 棋谱分类列表。
- 创建、重命名、排序、删除一级分类。
- 上传 `.cbf` 到指定分类。
- 查看棋谱转换状态。
- 查看转换后的标题、版本、大小、更新时间、checksum。
- 一键发布，让 App 订阅接口读到最新内容。
- 删除或隐藏线上棋谱。

后续可扩展：

- 用户 Key 生成、备注、启用/禁用、过期时间。
- 用户设备绑定。
- 用户购买状态、订阅套餐、权限包。
- 棋谱分类或单个棋谱的权限控制。
- 下载统计、用户活跃统计、引擎使用统计。
- 管理公告、App 版本提示、课程/棋谱包。
- 后台操作日志和回滚。

建议后台不要直接修改 App 本地数据，也不要绕开 Server 现有发布器直接写 `catalog.json`。所有操作应通过 Server API，统一走转换、校验、版本和发布流程。

## 6. 核心数据格式

### 6.1 FEN

App 和 Server 使用象棋 FEN 表示局面。常见格式：

```text
rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1
```

App 内部和 PFC 中常用 2 字段格式：

```text
棋盘/棋子布局 行棋方
```

示例：

```text
rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w
```

### 6.2 UCI 招法

引擎使用 UCI 坐标，例如：

```text
h2e2
```

App 和 Server 会转换为中文象棋招法，例如：

```text
炮二平五
```

### 6.3 WebSocket 分析消息

核心思想：

```text
App -> Server:
  hello / set_position / start_analysis / stop_analysis / update_options

Server -> App:
  ready / analysis_update / bestmove / error / busy
```

`analysis_update` 要保留：

- 原始 UCI 字段，方便调试。
- 中文招法字段，方便用户阅读。
- depth、score、time、nps、nodes、multipv。
- PV 招法列表。

### 6.4 PFC 棋谱格式

App 自有棋谱格式是 JSON，文件后缀为 `.pfc`。核心字段：

```json
{
  "format": "pikafish.pfc",
  "pfcVersion": 1,
  "type": "xiangqi_game",
  "id": "record-id",
  "title": "棋谱标题",
  "createdAt": "2026-06-14T12:00:00.000+08:00",
  "updatedAt": "2026-06-14T12:00:00.000+08:00",
  "initialFen": "fen w",
  "rootNodeId": "root",
  "currentNodeId": "root",
  "source": "subscription",
  "remoteRecordId": "rec-xxx",
  "remoteCategoryId": "cat-xxx",
  "remoteVersion": 1,
  "remoteChecksum": "sha256:xxx",
  "nodes": []
}
```

节点结构：

```json
{
  "id": "n1",
  "parentId": "root",
  "ply": 1,
  "beforeFen": "fen w",
  "afterFen": "fen b",
  "moveUci": "h2e2",
  "moveText": "炮二平五",
  "comment": "这一步的注释",
  "children": ["n2", "n3"],
  "mainChildId": "n2"
}
```

约定：

- `children` 表示分支。
- `mainChildId` 表示默认主线。
- `comment` 显示到 App 导航页的注释区。
- `source = "subscription"` 表示来自线上订阅。
- `remoteVersion` 和 `remoteChecksum` 用于判断是否可更新。

### 6.5 CBF 棋谱来源

服务端可以读取象棋桥导出的 `.cbf`。App 不直接读取 `.cbf`。

导入流程：

```text
.cbf
-> CBF XML 解析
-> 坐标转 UCI
-> 生成中文招法
-> 保留分支和注释
-> 输出 .pfc
-> 更新 catalog.json
```

### 6.6 catalog.json

线上订阅接口读取 `server/data/online-records/catalog.json`。

核心结构：

```json
{
  "version": 1,
  "updatedAt": "2026-06-14T12:00:00.000+08:00",
  "categories": [
    {
      "id": "cat-midgame",
      "title": "中局",
      "sortOrder": 10,
      "recordCount": 12,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false
    }
  ],
  "records": [
    {
      "id": "rec-midgame-xxxx",
      "categoryId": "cat-midgame",
      "title": "五六炮之车八进五",
      "fileName": "五六炮之车八进五.pfc",
      "pfcPath": "pfc/五六炮之车八进五.pfc",
      "version": 1,
      "checksum": "sha256:xxx",
      "sizeBytes": 12345,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false,
      "sortOrder": 10,
      "updatedAt": "2026-06-14T12:00:00.000+08:00"
    }
  ]
}
```

权限字段当前只是预留，第一版默认全部可见、可下载。后续后台会控制这些字段。

## 7. 关键配置

服务端配置见：

```text
server/.env.example
```

关键字段：

```text
PORT=8787
ACCESS_KEY=change-me
ENGINE_THREADS=1
ENGINE_HASH_MB=64
MAX_ENGINE_PROCESSES=3
MAX_ENGINE_QUEUE=20
ENGINE_QUEUE_TIMEOUT_MS=15000
ONLINE_RECORD_IMPORT_ROOT=data/online-record-import
ONLINE_RECORD_ROOT=data/online-records
```

说明：

- `ACCESS_KEY` 是 App 访问线上服务的密钥，生产环境不能使用默认值。
- `MAX_ENGINE_PROCESSES` 控制服务器同时启动多少个 Pikafish 进程。
- 4 核 8G 测试服务器建议先用 `MAX_ENGINE_PROCESSES=3`。
- `ONLINE_RECORD_IMPORT_ROOT` 是 `.cbf` 导入源。
- `ONLINE_RECORD_ROOT` 是线上订阅发布目录。

App 设置中已有：

- 服务器地址。
- Access Key。
- 线上/本地引擎切换。
- 线上引擎思考时间等配置。
- 本地引擎 Threads、Hash、MultiPV、Ponder 等配置。
- 候选招数量。
- 箭头颜色。
- 棋盘棋子主题。

## 8. 常用命令

### 8.1 Server

安装依赖：

```powershell
cd D:\js\pikafish_app\server
npm install
```

开发启动：

```powershell
npm run dev
```

生产构建：

```powershell
npm run build
```

类型检查：

```powershell
npm run typecheck
```

测试：

```powershell
npm test
```

导入 `.cbf` 并发布线上订阅棋谱：

```powershell
npm run records:import
```

构建后导入：

```powershell
npm run records:import:build
```

部署预检查：

```powershell
npm run deploy:preflight
```

服务探测：

```powershell
npm run deploy:probe
```

告警检查：

```powershell
npm run deploy:alert-check:build
```

### 8.2 App

进入 Flutter 项目：

```powershell
cd D:\js\pikafish_app\apps\mobile
```

拉取依赖：

```powershell
flutter pub get
```

静态检查：

```powershell
flutter analyze
```

运行测试：

```powershell
flutter test
```

只跑棋谱测试：

```powershell
flutter test test/game_record
```

连接 Android 设备运行：

```powershell
flutter run
```

打 debug 包：

```powershell
flutter build apk --debug
```

打 release 包：

```powershell
flutter build apk --release
```

### 8.3 编码检查

提交前建议检查是否出现 Unicode replacement character：

```powershell
rg -n "\x{FFFD}" .
```

如果发现中文乱码，先修复编码，再继续业务开发。

## 9. 已完成阶段

### 阶段 1：真实订阅接口对接

状态：已完成。

完成内容：

- 服务端提供真实 HTTP 订阅接口。
- App 从 mock 订阅仓库切换到真实 HTTP 仓库。
- 支持分类列表、分类下棋谱列表、PFC 下载。
- 下载后保存到 App “已保存”棋谱中。

### 阶段 2：下载体验和版本机制

状态：已完成。

完成内容：

- 分类/棋谱列表加载失败可重试。
- 显示已下载状态。
- 同版本禁止重复下载。
- 只有线上版本更高才允许更新。
- 更新前弹窗提醒会覆盖本地修改。
- 更新后覆盖本地同一条订阅棋谱，不新增重复记录。

### 阶段 3：服务端棋谱内容来源

状态：已完成。

完成内容：

- 服务端读取象棋桥 `.cbf`。
- 转换为 App 可读 `.pfc`。
- 保留主线、分支和注释。
- 生成 `catalog.json`。
- 维护版本和 checksum。
- CBF 标题为空时使用源文件名。
- 导入后 App 能下载、打开、导航、显示注释。
- 点击下一步/播放时，导航高亮会自动滚动保持可见。

## 10. 未完成阶段

### 阶段 4：Web 总后台

状态：待设计和实现。

第一版目标：

- 新增后台项目。
- 新增后台认证。
- 后台管理一级分类。
- 后台上传 `.cbf`。
- 后台触发转换和发布。
- 后台查看转换结果、错误、版本、更新时间。

扩展目标：

- 用户 Key 管理。
- 用户权限管理。
- 购买状态管理。
- 棋谱权限包。
- 下载统计和基础数据看板。
- 后台操作日志。

### 阶段 5：线上棋谱功能增强

状态：未完成。

候选内容：

- 线上订阅搜索、筛选、排序。
- 批量下载。
- 下载后直接打开。
- 删除本地订阅副本。
- 分类版本同步。
- 多级分类。
- 订阅课程同步。

### 其他未完成项

- 真实拍照/图库识别棋盘。
- 用户账号、付费和套餐。
- iOS 真机适配、签名、打包。
- 真实线上服务器公网压测和长期监控。
- UI 视觉精修和完整产品截图对齐。
- 后台数据可视化。

## 11. 推荐阶段 4 技术方案

建议采用：

```text
apps/admin: React + Vite + TypeScript
server/src/admin: Node.js 管理 API
```

理由：

- 后台是表单、列表、上传、状态查看、权限配置为主，React/Vite 更适合快速搭建。
- 不影响 Flutter App。
- Server 可以复用已有 `.cbf -> .pfc` 转换和发布模块。
- 后续用户、Key、权限、统计都适合继续扩展在后台。

第一版后台不建议做得太重：

- 不上复杂 RBAC。
- 不上完整支付系统。
- 不上复杂图表。
- 不做多级分类。
- 不做 App 端 CBF 解析。

先把“后台上传 CBF -> 服务端转换 -> App 可下载”闭环做成可用产品。

## 12. 新会话接手建议

新会话开始时，建议先读：

```text
D:\js\pikafish_app\docs\project-context.md
D:\js\pikafish_app\docs\superpowers\specs\2026-06-13-online-record-real-api-design.md
D:\js\pikafish_app\docs\superpowers\specs\2026-06-13-online-record-download-version-experience-design.md
D:\js\pikafish_app\docs\superpowers\specs\2026-06-13-server-record-source-design.md
D:\js\pikafish_app\server\src\records\import\onlineRecordPublisher.ts
D:\js\pikafish_app\apps\mobile\lib\features\game_record\
```

阶段 4 正式开工前，建议先写：

```text
docs/superpowers/specs/YYYY-MM-DD-admin-console-design.md
docs/superpowers/plans/YYYY-MM-DD-admin-console-implementation.md
```

实现顺序建议：

1. 后台总设计文档。
2. 后台实现计划。
3. Server 管理 API。
4. Admin Web 项目骨架。
5. 分类管理页面。
6. CBF 上传和转换页面。
7. 发布流程和错误展示。
8. 后续 Key/权限/用户模块。

## 13. 注意事项

- 不要把真实 access key、服务器私密路径、生产 `.env` 提交进仓库。
- 不要把用户的引擎 exe、私有 NNUE、私密配置当成普通源码处理。
- App 不做后台职责，后台不直接改 App 本地数据。
- `.cbf` 转换逻辑只放服务端。
- `.pfc` 是 App 当前标准棋谱格式，后续兼容升级要保留 `pfcVersion`。
- 权限字段要提前保留，但第一版不强接支付。
- 线上发布目录更新要尽量原子化，避免 App 读到半成品 catalog。
- 后台上传失败要显示清楚错误原因，包括文件名、走法序号、CBF value、错误信息。
- 长期维护时要保持中文文档优先，方便后续交接。
