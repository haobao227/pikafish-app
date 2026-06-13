# 服务端棋谱内容来源设计

## 背景

线上订阅第一阶段已经跑通：

- App 通过 `/api/records/categories` 获取一级分类。
- App 通过 `/api/records/categories/:categoryId/records` 获取分类下棋谱列表。
- App 通过 `/api/records/records/:recordId/download` 下载 `.pfc`，并保存到本地“已保存”棋谱。
- 服务端当前从 `server/data/online-records/catalog.json` 和 `server/data/online-records/pfc/*.pfc` 提供数据。

现在的问题是：`catalog.json` 和 `.pfc` 仍然需要手工维护。用户实际维护棋谱时，主要来源是象棋桥导出的 `.cbf` 文件。阶段 3 要解决“服务端棋谱内容从哪里来、如何变成 App 可识别的订阅棋谱”。

## 目标

1. 服务端提供可复用的 `.cbf -> .pfc` 转换核心。
2. 第一版提供 CLI 批量导入工具，把本地分类目录下的 `.cbf` 批量转换成订阅目录。
3. 自动生成或更新 `catalog.json`，供现有线上订阅接口继续读取。
4. 保留原始 `.cbf` 文件备份，方便后续排查转换问题。
5. 使用稳定的 `recordId`、`version` 和 `checksum`，让 App 现有“已下载/可更新”机制继续生效。
6. 转换结果保留主线、分支、注释和中文招法。
7. 转换模块后续可被 Web 后台上传接口复用。

## 非目标

本阶段不做以下内容：

- 不做 Web 后台页面。
- 不做真实 HTTP 上传接口。
- 不做账号、付费、权限判断的真实业务接入。
- 不做 App 端 `.cbf` 解析。
- 不做 `.cbr`、`.xqf`、`.pgn` 等其他格式解析。
- 不做多级分类，仍然只支持一级分类。
- 不做在线编辑分类和棋谱元数据。

## 推荐方案

采用“转换核心模块 + CLI 批量工具 + 后续上传 API 复用”的方案。

第一版先做可命令行运行的导入流程：

```text
CBF 文件/目录
-> CBF 解析器
-> PFC 转换器
-> 订阅目录发布器
-> catalog.json + pfc/*.pfc + original/*.cbf
-> App 继续通过现有 API 下载 .pfc
```

后续 Web 后台上线时，上传接口不重新实现转换，只调用同一套 CBF 解析和 PFC 生成模块。

## 目录设计

新增导入源目录：

```text
server/data/online-record-import/
  categories.json
  sources/
    中局-五六炮攻杀技巧/
      五六炮炮8进4变.cbf
      五六炮炮8进平车.cbf
```

继续使用发布目录：

```text
server/data/online-records/
  catalog.json
  import-state.json
  original/
    rec-cat-midgame-wuliupao-a1b2c3d4.cbf
  pfc/
    rec-cat-midgame-wuliupao-a1b2c3d4.pfc
```

`online-record-import` 是人工维护的源文件区。  
`online-records` 是 App 线上订阅接口读取的发布区。

### categories.json

`categories.json` 描述一级分类和默认发布属性：

```json
{
  "version": 1,
  "categories": [
    {
      "id": "cat-midgame-wuliupao",
      "title": "中局-五六炮攻杀技巧",
      "sourceDir": "中局-五六炮攻杀技巧",
      "sortOrder": 10,
      "accessTier": "free",
      "entitlementKey": null,
      "locked": false
    }
  ]
}
```

规则：

- `id` 必须稳定，后续不要随便改，否则 App 会认为是新分类。
- `sourceDir` 是 `sources/` 下的相对目录，不能包含 `../`。
- `accessTier`、`entitlementKey`、`locked` 先作为权限口子保留，第一版默认免费。
- 分类只支持一级，不递归生成子分类。

## 数据流

1. 管理者把 `.cbf` 放入 `server/data/online-record-import/sources/<分类目录>/`。
2. 管理者运行：

   ```powershell
   cd D:\js\pikafish_app\server
   npm run records:import
   ```

3. CLI 读取 `categories.json`。
4. CLI 扫描每个分类目录下的 `.cbf`。
5. 对每个 `.cbf`：
   - 读取文件内容。
   - 计算源文件 checksum。
   - 解析 CBF XML。
   - 转换为 PFC 树。
   - 生成稳定 `recordId`。
   - 根据 `import-state.json` 计算版本。
   - 写入 `pfc/<recordId>.pfc`。
   - 复制原始文件到 `original/<recordId>.cbf`。
6. CLI 生成新的 `catalog.json`。
7. 现有 `/api/records` 接口无需改动即可读取新发布目录。

## CBF 解析规则

象棋桥导出的 `.cbf` 是 UTF-8 XML：

```xml
<ChineseChessRecord Version="1.0">
  <Head>
    <Name>无标题</Name>
    <DateCreated>2026-06-06 23:43:55</DateCreated>
    <DateModified>2026-06-06 23:44:16</DateModified>
    <ECCO>A51</ECCO>
    <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
  </Head>
  <MoveList>
    <Move value="00-00" />
    <Move value="77-57" />
  </MoveList>
</ChineseChessRecord>
```

解析器需要读取：

- `Head/Name`
- `Head/FEN`
- `Head/DateCreated`
- `Head/DateModified`
- `Head/ECCO`
- `MoveList/Move`
- 每个 `Move` 的 `value`
- 每个 `Move` 的 `branch`
- 每个 `Move` 的 `end`
- 每个 `Move` 内的 `CDATA` 注释

`00-00` 是起始占位，不生成真实走子节点。

## CBF 坐标转换

CBF move value：

```text
77-57
```

表示：

```text
from x=7, y=7
to   x=5, y=7
```

转换到 UCI：

```text
file = x -> a-i
rank = 9 - y
```

所以：

```text
77 -> h2
57 -> f2
77-57 -> h2f2
```

转换器必须校验：

- `value` 格式只能是 `NN-NN`。
- `x` 必须在 `0..8`。
- `y` 必须在 `0..9`。
- 起点必须有棋子。
- 走子后必须能生成合法 FEN。

第一版不做完整象棋规则裁判，但必须保证棋子确实从起点移动到终点，不能凭空走子。

## 分支解析规则

CBF 的 `MoveList` 是深度优先展开的棋谱树。

采用已经在长样本上验证过的规则：

```text
current = root
branchStack = []

for each Move:
  if value == "00-00":
    continue

  node = create child of current

  if Move has branch="1":
    branchStack.push(current)

  if Move has end="1":
    if branchStack is not empty:
      current = branchStack.pop()
    else:
      current = node
  else:
    current = node
```

含义：

- `branch="1"`：当前这一支之后还有同级分支，需要记住父节点。
- `end="1"`：当前这一支结束，回到最近的分支父节点。
- `branch="1" end="1"`：一招结束的分支，并且后面还有同级分支。

转换后的 PFC 节点：

- `children` 按 CBF 出现顺序保存。
- `mainChildId` 默认使用第一个子节点。
- `comment` 使用 CBF 的 `CDATA`。
- `moveText` 使用服务端中文招法转换生成。

## PFC 输出规则

转换后的 `.pfc` 必须符合 App 当前 `PfcCodec`：

```json
{
  "format": "pikafish.pfc",
  "pfcVersion": 1,
  "type": "xiangqi_game",
  "id": "remote-rec-cat-midgame-wuliupao-a1b2c3d4",
  "title": "五六炮炮8进4变",
  "createdAt": "2026-06-13T12:00:00.000+08:00",
  "updatedAt": "2026-06-13T12:00:00.000+08:00",
  "initialFen": "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w",
  "rootNodeId": "root",
  "currentNodeId": "root",
  "source": "subscription",
  "remoteRecordId": "rec-cat-midgame-wuliupao-a1b2c3d4",
  "remoteCategoryId": "cat-midgame-wuliupao",
  "remoteVersion": 1,
  "remoteChecksum": "sha256:0123456789abcdef",
  "nodes": []
}
```

注意：

- `initialFen` 输出 2 字段 FEN：棋盘 + 行棋方。
- `source` 固定为 `subscription`。
- `remoteRecordId`、`remoteCategoryId`、`remoteVersion`、`remoteChecksum` 必须和 `catalog.json` 中一致。
- `currentNodeId` 第一版设为 `root`，App 打开后从起点浏览。
- `id` 可以使用 `remote-<recordId>`，App 保存时会继续保留本地保存 ID。

## recordId、版本和 checksum

### recordId

`recordId` 必须稳定。第一版规则：

```text
recordId = "rec-" + categoryId 去掉 "cat-" 前缀 + "-" + sha1(categoryId + "/" + sourceRelativePath).slice(0, 8)
```

示例：

```text
categoryId: cat-midgame-wuliupao
sourceRelativePath: 中局-五六炮攻杀技巧/五六炮炮8进4变.cbf
recordId: rec-midgame-wuliupao-a1b2c3d4
```

这样同一个分类下同一个文件路径会得到相同 ID；文件内容变化不会改变 ID。

### checksum

checksum 使用源 `.cbf` 文件内容计算：

```text
sha256:<hex>
```

### version

版本通过 `import-state.json` 维护：

```json
{
  "version": 1,
  "records": {
    "rec-midgame-wuliupao-a1b2c3d4": {
      "sourceChecksum": "sha256:old",
      "publishedChecksum": "sha256:old-pfc",
      "publishedVersion": 1,
      "sourceRelativePath": "中局-五六炮攻杀技巧/五六炮炮8进4变.cbf",
      "updatedAt": "2026-06-13T12:00:00.000+08:00"
    }
  }
}
```

规则：

- 新棋谱：`version = 1`。
- 旧棋谱且源 checksum 不变：版本不变。
- 旧棋谱且源 checksum 变化：版本 +1。
- 源文件删除：第一版从新的 `catalog.json` 中移除；历史下载过的用户本地棋谱不受影响。

## catalog.json 生成规则

生成后的 `catalog.json` 仍使用现有线上订阅接口的数据结构：

```json
{
  "version": 1,
  "updatedAt": "2026-06-13T12:00:00.000+08:00",
  "categories": [],
  "records": []
}
```

分类来自 `online-record-import/categories.json`。  
记录来自成功转换的 `.cbf`。

每条记录：

- `id`：稳定 `recordId`。
- `categoryId`：所属分类。
- `title`：优先使用 CBF `Head/Name`，如果为空则使用文件名去后缀。
- `fileName`：`<title>.pfc`。
- `pfcPath`：`pfc/<recordId>.pfc`。
- `version`：版本规则计算。
- `checksum`：源文件 checksum。
- `sizeBytes`：生成的 PFC 文件字节数。
- `accessTier`、`entitlementKey`、`locked`：继承分类默认值。
- `sortOrder`：按文件名排序，步长为 10。
- `updatedAt`：源文件变化时刷新；未变化时保留旧时间。

## CLI 行为

命令：

```powershell
npm run records:import
```

默认路径：

- 导入根目录：`server/data/online-record-import`
- 发布根目录：`server/data/online-records`

支持环境变量覆盖：

```powershell
$env:ONLINE_RECORD_IMPORT_ROOT="D:\records\import"
$env:ONLINE_RECORD_ROOT="D:\records\published"
npm run records:import
```

输出示例：

```text
线上棋谱导入完成
分类: 1
成功: 12
跳过: 0
失败: 1

失败列表:
- 中局-五六炮攻杀技巧/错误样例.cbf: 起点无棋子 value=77-57 moveIndex=12
```

如果存在失败：

- CLI 退出码为 `1`。
- 成功的文件可以先写入临时目录。
- 只有所有文件成功时才替换正式 `catalog.json` 和 `pfc/` 文件，避免发布半成品。

## 错误处理

转换错误必须带上下文：

- 文件路径。
- move index。
- CBF `value`。
- 错误原因。

常见错误：

- `categories.json` 不存在或格式错误。
- 分类 `sourceDir` 越界。
- CBF 不是合法 XML。
- CBF 缺少 `Head/FEN`。
- CBF move value 坐标非法。
- 起点没有棋子。
- 分支栈异常。
- 生成的 PFC 无法通过基础校验。

CLI 不应吞掉错误，也不应只打印 JavaScript 原始堆栈给用户；应打印中文摘要，同时保留详细错误信息方便排查。

## 测试策略

### CBF 解析测试

- 能读取短 CBF 的 `FEN` 和走法。
- 能读取长 CBF 的 `branch/end` 和 `CDATA` 注释。
- 能跳过 `00-00` 起始占位。
- 非法 XML 有清晰错误。

### 坐标和走子测试

- `77-57` 转为 `h2f2`。
- 起点没有棋子时报错。
- 每走一步生成新的 `afterFen`。
- 中文招法能够随局面连续生成。

### 分支树测试

- 长 CBF 转换后节点数符合预期。
- 至少一个节点拥有 3 个分支。
- 注释数量不丢失。
- `mainChildId` 指向第一个子节点。

### 发布器测试

- 生成 `catalog.json`。
- 生成 `pfc/*.pfc`。
- 复制 `original/*.cbf`。
- 内容不变时版本不变。
- 内容变化时版本 +1。
- 失败时不覆盖旧发布目录。

### 接口兼容测试

- 生成目录后，现有 `OnlineRecordCatalog` 能读取分类和记录。
- 下载接口返回的 `.pfc` 能被 App 的 PFC 结构识别。

## 后续扩展

后续 Web 后台可以复用本阶段模块：

```text
后台上传 .cbf
-> 保存原始文件
-> 调用 cbfToPfcConverter
-> 更新数据库或发布目录
-> App 下载 .pfc
```

后续还可以扩展：

- 上传接口。
- Web 后台分类管理。
- 单个棋谱重新转换。
- 课程封面、作者、简介。
- 付费权限。
- 多级分类。
- CBR、XQF、PGN 等格式转换。
