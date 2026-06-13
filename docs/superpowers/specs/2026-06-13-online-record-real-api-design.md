# 线上订阅真实接口设计

## 目标

把已经验证通过的 App 端“线上订阅”入口从 mock 数据切换为真实 HTTP 接口。第一阶段只打通分类列表、分类下棋谱列表、下载 `.pfc` 并保存到本地“已保存”棋谱这条链路。

这个阶段不做 Web 后台、不做 `.cbf` 转 `.pfc`、不做账号付费系统。服务端先用本地静态目录和 JSON 清单提供数据，后续 Web 后台上线后可以把同一套接口背后的数据源换成数据库。

## 当前基础

App 端已经有：

- `OnlineRecordRepository` 抽象接口。
- `MockOnlineRecordRepository` mock 实现。
- `OnlineRecordCategory` 和 `OnlineRecordSummary` 模型。
- `OnlineRecordSubscriptionDialog` 弹框 UI。
- 下载后调用 `GameRecordController.saveDownloadedSubscription()` 保存到本地。
- PFC 已支持 `source`、`remoteRecordId`、`remoteCategoryId`、`remoteVersion`、`remoteChecksum`、`downloadedAt` 等订阅元数据。

服务端当前是 Node.js/TypeScript 服务：

- WebSocket 用于引擎分析。
- HTTP 已有 `/healthz`、`/status`、`/metrics`。
- 当前 HTTP 路由集中在 `server/src/http/statusRoutes.ts`。

## 推荐方案

采用“静态订阅目录 + REST API + App HTTP 仓库”的方案。

服务端新增一个本地订阅目录：

```text
server/data/online-records/
  catalog.json
  pfc/
    rec-wuliupao-001.pfc
    rec-wuliupao-002.pfc
```

`catalog.json` 负责描述一级分类和棋谱元数据，`pfc/` 目录负责存放 App 可直接读取的 `.pfc` 文件。服务端启动后按需读取这些文件，并通过 HTTP 接口返回给 App。

选择这个方案的原因：

- 第一版不需要数据库和后台管理系统，部署最快。
- App 不需要理解 `.cbf` 或 `.cbr`。
- 后续 Web 后台只要继续产出同样结构的数据，App 端不需要重写。
- 权限字段可以先返回但全部放行，后续接账号/付费时复用字段。

## API 设计

所有接口第一版都放在 `/api/records` 下。

### 鉴权

第一版复用现有服务端 `ACCESS_KEY`，App 请求时带：

```http
x-access-key: <access key>
```

如果 App 的 access key 为空，客户端不发送该 header。服务端第一阶段按现有分析服务的测试习惯要求 header 正确，后续做公开订阅或账号登录时再切换为用户 token。

错误响应统一为：

```json
{
  "ok": false,
  "code": "unauthorized",
  "message": "Unauthorized"
}
```

### 获取分类列表

```http
GET /api/records/categories
```

成功响应：

```json
{
  "ok": true,
  "categories": [
    {
      "id": "cat-midgame-wuliupao",
      "title": "中局-五六炮攻杀技巧",
      "sortOrder": 10,
      "recordCount": 12,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false,
      "updatedAt": "2026-06-13T12:00:00.000+08:00"
    }
  ]
}
```

### 获取分类下棋谱列表

```http
GET /api/records/categories/:categoryId/records
```

成功响应：

```json
{
  "ok": true,
  "categoryId": "cat-midgame-wuliupao",
  "records": [
    {
      "id": "rec-wuliupao-001",
      "categoryId": "cat-midgame-wuliupao",
      "title": "五六炮炮8进4变",
      "fileName": "五六炮炮8进4变.pfc",
      "version": 1,
      "checksum": "sha256:rec-wuliupao-001-v1",
      "sizeBytes": 58320,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false,
      "updatedAt": "2026-06-13T12:00:00.000+08:00"
    }
  ]
}
```

分类不存在时：

```json
{
  "ok": false,
  "code": "category_not_found",
  "message": "Category not found"
}
```

### 下载棋谱

```http
GET /api/records/records/:recordId/download
```

成功响应直接返回 `.pfc` JSON，`content-type` 使用 `application/json; charset=utf-8`：

```json
{
  "format": "pikafish.pfc",
  "pfcVersion": 1,
  "record": {
    "id": "local-generated-or-server-id",
    "title": "五六炮炮8进4变",
    "createdAt": "2026-06-13T12:00:00.000+08:00",
    "updatedAt": "2026-06-13T12:00:00.000+08:00",
    "source": "subscription",
    "remoteRecordId": "rec-wuliupao-001",
    "remoteCategoryId": "cat-midgame-wuliupao",
    "remoteVersion": 1,
    "remoteChecksum": "sha256:rec-wuliupao-001-v1",
    "downloadedAt": "2026-06-13T12:00:00.000+08:00",
    "tree": {
      "initialFen": "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w",
      "root": {
        "id": "root",
        "move": null,
        "comment": "",
        "children": []
      }
    }
  }
}
```

App 下载后仍然会用 `PfcCodec.decode()` 校验：

- `format == "pikafish.pfc"`
- `pfcVersion == 1`
- `record.tree.initialFen` 可解析
- 节点结构合法

如果服务端 `.pfc` 里缺少订阅元数据，App 会用列表中的 summary 元数据补齐。

## 错误码

第一阶段使用这些错误码：

| HTTP | code | App 显示 |
| --- | --- | --- |
| 401 | `unauthorized` | 订阅接口未授权 |
| 403 | `record_locked` | 棋谱无下载权限 |
| 404 | `category_not_found` | 分类不存在 |
| 404 | `record_not_found` | 棋谱不存在 |
| 500 | `catalog_invalid` | 订阅目录配置错误 |
| 500 | `record_file_missing` | 棋谱文件缺失 |

App 第一版不需要把错误码全部展示给用户，只需要把它们映射成清晰的中文提示，并保留原始 code 方便调试。

## 服务端数据结构

`catalog.json` 使用一个对象保存一级分类和棋谱列表：

```json
{
  "version": 1,
  "updatedAt": "2026-06-13T12:00:00.000+08:00",
  "categories": [
    {
      "id": "cat-midgame-wuliupao",
      "title": "中局-五六炮攻杀技巧",
      "sortOrder": 10,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false,
      "updatedAt": "2026-06-13T12:00:00.000+08:00"
    }
  ],
  "records": [
    {
      "id": "rec-wuliupao-001",
      "categoryId": "cat-midgame-wuliupao",
      "title": "五六炮炮8进4变",
      "fileName": "五六炮炮8进4变.pfc",
      "pfcPath": "pfc/rec-wuliupao-001.pfc",
      "version": 1,
      "checksum": "sha256:rec-wuliupao-001-v1",
      "sizeBytes": 58320,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false,
      "sortOrder": 10,
      "updatedAt": "2026-06-13T12:00:00.000+08:00"
    }
  ]
}
```

服务端读取时需要校验：

- `version` 必须为 `1`。
- 分类 `id` 唯一。
- 棋谱 `id` 唯一。
- 每条棋谱的 `categoryId` 必须存在。
- `pfcPath` 必须留在订阅根目录内，不能用 `../` 逃逸。
- 被下载的 `.pfc` 必须是合法 JSON。

## App 接入设计

新增 `HttpOnlineRecordRepository` 实现现有 `OnlineRecordRepository`：

```dart
class HttpOnlineRecordRepository implements OnlineRecordRepository {
  HttpOnlineRecordRepository({
    required Uri baseUri,
    required String accessKey,
    HttpClient Function()? clientFactory,
  });
}
```

`baseUri` 从现有分析服务器地址推导：

| 分析地址 | 订阅 API 地址 |
| --- | --- |
| `ws://10.0.2.2:8787` | `http://10.0.2.2:8787` |
| `wss://example.com/ws` | `https://example.com` |
| `wss://api.example.com/analysis` | `https://api.example.com` |

第一版不新增单独设置项，直接复用“引擎设置”里的服务器地址和 access key。后续如果订阅服务独立部署，再加单独配置。

App 数据流：

```text
用户点击线上订阅
-> OnlineRecordSubscriptionDialog.loadCategories()
-> HttpOnlineRecordRepository.loadCategories()
-> GET /api/records/categories
-> 用户点击分类
-> GET /api/records/categories/:categoryId/records
-> 用户选中棋谱并点击下载
-> GET /api/records/records/:recordId/download
-> PfcCodec.decode()
-> GameRecordController.saveDownloadedSubscription()
-> 保存到已保存
```

## 测试策略

服务端测试：

- 分类接口成功返回排序后的分类。
- 分类下棋谱列表只返回该分类的记录。
- 下载接口返回 `.pfc` JSON。
- access key 错误返回 401。
- 分类不存在返回 `category_not_found`。
- 棋谱不存在返回 `record_not_found`。
- `pfcPath` 目录逃逸会被拒绝。

App 测试：

- HTTP 仓库能解析分类响应。
- HTTP 仓库能解析棋谱列表响应。
- HTTP 仓库能下载 `.pfc` 并补齐订阅元数据。
- 401 映射为“订阅接口未授权”。
- 非法 `.pfc` 映射为“棋谱格式错误”。
- App 集成测试使用注入的 HTTP 仓库验证下载后进入“已保存”。

## 验收标准

- 服务端启动后，浏览器或 curl 能访问 `/api/records/categories`。
- App 点击“线上订阅”显示真实服务端分类。
- 点击分类显示真实服务端棋谱。
- 选中棋谱点击下载后，本地“已保存”列表出现该棋谱。
- 重复下载同一个 `remoteRecordId` 时覆盖本地副本，不产生重复条目。
- 断网、401、404、非法 PFC 都有中文错误提示。
- mock 仓库仍保留，方便测试和离线开发。

## 后续阶段接口预留

第一阶段只实现真实接口对接。后续阶段沿用这些字段继续扩展：

- `version` 用于线上棋谱更新提醒。
- `checksum` 用于下载校验和避免重复下载。
- `accessTier`、`entitlementKey`、`locked` 用于账号付费权限。
- `sortOrder` 用于后台排序。
- `updatedAt` 用于增量更新和“最近更新”排序。
