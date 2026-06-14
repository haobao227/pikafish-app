# Pikafish 项目上下文总览

本文档用于交接当前项目状态，让新的会话或开发者可以快速理解 App、Server、Admin 后台之间的职责边界和常用命令。

## 项目根目录

`D:\js\pikafish_app`

## 项目结构

- `apps/mobile`：Flutter 手机 App。负责棋盘 UI、局面编辑、引擎分析、棋谱导航、本地保存、线上订阅下载等用户侧功能。
- `apps/admin`：Web 总后台。负责管理员登录、棋谱分类维护、CBF 上传、发布线上订阅棋谱。后续会继续承载用户 Key、权限、付费、数据统计等后台能力。
- `server`：Node.js 服务端。负责 WebSocket 引擎分析、Pikafish 进程管理、线上棋谱目录接口、CBF 到 PFC 的导入发布、后台管理 API。
- `docs`：中文设计文档、部署文档、阶段计划和交接资料。
- `assets`：项目公共素材和参考资源。Flutter App 运行素材主要在 `apps/mobile/assets` 下。

## App 职责

- 支持中国象棋棋盘、棋子主题切换、局面编辑、FEN 粘贴和基础合法性检查。
- 支持线上引擎和本地引擎两种分析来源。
- 支持多候选招、中文招法、箭头展示、导航、趋势图、用时等分析页面。
- 支持棋谱复制、粘贴、保存、打开、历史记录、分支导航、注释显示和播放。
- 支持线上订阅棋谱入口，下载服务端发布的 `.pfc` 棋谱并保存到本地已保存棋谱中。
- App 第一版不解析 `.cbf`，也不做后台管理、权限判断和付费逻辑。

## Server 职责

- 通过 WebSocket 为 App 提供在线引擎分析。
- 管理 Pikafish 引擎进程池、队列、超时、日志、监控和部署模板。
- 提供线上棋谱订阅接口：分类列表、分类下棋谱列表、棋谱下载。
- 扫描 `server\data\online-record-import\sources` 下的源棋谱，生成 App 可识别的 `.pfc`。
- 提供后台管理接口：登录信息校验、分类管理、CBF 上传、发布棋谱。

## Admin 后台职责

- 使用 `ADMIN_TOKEN` 进行第一版管理员登录。
- 展示后台概览页面。
- 创建线上棋谱一级分类。
- 上传 `.cbf` 源棋谱到指定分类。
- 触发发布，把源棋谱转换为 `.pfc` 并刷新线上订阅目录。
- 后续扩展：用户 Key、权限套餐、购买状态、下载统计、运行状态、可视化报表。

## 核心数据格式

- `FEN`：App 和引擎之间的局面表达。
- `UCI`：引擎原始招法坐标，例如 `h2e2`。
- `中文招法`：App 展示给用户的招法文本，例如 `炮二平五`。
- `.pfc`：本项目 App 内部棋谱格式，使用 JSON 保存局面、主线、分支、注释、元信息。
- `.cbf`：象棋桥导出的源棋谱格式。第一版由服务端转换，不在 App 端解析。
- `catalog.json`：线上订阅目录索引，记录分类、棋谱、版本、文件路径、权限口子等信息。

## 常用命令

### Server

```powershell
cd D:\js\pikafish_app\server
npm run typecheck
npm test
npm run build
npm run records:import
```

### Admin

```powershell
cd D:\js\pikafish_app\apps\admin
npm test
npm run build
npm run dev
```

### Mobile

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record
flutter analyze
```

## 最近一次全量验证

2026-06-14 已完成阶段 4 全量验证：

- ✅ Server：`npm run typecheck`
- ✅ Server：`npm test`
- ✅ Server：`npm run build`
- ✅ Admin：`npm test`
- ✅ Admin：`npm run build`
- ✅ Mobile：`flutter test test/game_record`
- ✅ 编码检查：未发现 Unicode replacement character。

## 已完成阶段

- ✅ 阶段 1：线上订阅真实接口对接。
- ✅ 阶段 2：下载体验和版本机制。
- ✅ 阶段 3：服务端棋谱内容来源，支持 CBF 源文件导入、PFC 生成、注释和分支保留。
- ✅ 阶段 4：Web 总后台第一版，实现后台认证、分类管理、CBF 上传、发布、Admin 前端页面和部署交接文档。

## 未完成和后续扩展

- ❌ 真机全量回归和线上服务器真实联调。
- ❌ 拍照识别真实模型或服务接入。
- ❌ 用户账号、Key、付费和权限系统。
- ❌ 后台数据统计、下载统计、运行监控可视化。
- ❌ 线上订阅多级分类、搜索、筛选、批量下载、删除本地副本。
- ❌ iOS 打包、签名和真机适配。
- ❌ UI 细节统一设计和完整视觉打磨。

## 重要约定

- App 下载线上棋谱时接收服务端发布后的 `.pfc`，不直接处理 `.cbf`。
- 服务端可以保存原始 `.cbf`，但对 App 下发的数据必须是稳定的 `.pfc`。
- 当前权限字段先作为接口口子保留，默认用户可以访问全部线上棋谱。
- Admin 后台是总后台，不只服务棋谱上传，后续也会加入用户、权限、Key、统计等能力。
