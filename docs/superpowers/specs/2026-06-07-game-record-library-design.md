# Pikafish 棋谱读取、保存与订阅格式设计

Date: 2026-06-07
Status: Draft for user review
Project root: `D:\js\pikafish_app`

## 1. 目标

实现一套可长期扩展的棋谱系统，用于支撑 App 内的局面复制、棋谱复制、粘贴、保存、打开、历史记录、导航、分支招法、注释，以及后续服务端订阅棋谱下载。

第一版要同时满足两类需求：

1. 用户在 App 内下棋、分析、回退、变招时，导航页能自动形成可浏览的棋谱树。
2. 后台可以从象棋桥导出的 `.cbf` 文件转换出 App 可直接打开的 `.pfc` 文件。

本次按已经确认的 B 方案推进：第一版就直接把棋谱做成树结构，支持主线、分支、注释和当前节点导航，而不是先做只能前进后退的线性棋谱。

## 2. 非目标

- 第一版不直接解析 `.cbr` 二进制文件。`.cbr` 可以作为服务端保存的原始备份，但导入优先使用象棋桥可导出的 `.cbf`。
- 第一版不实现外部存储导出、分享、云同步、账号订阅权限控制。
- 第一版不做复杂棋谱搜索、课程分类、章节目录。
- 第一版不保证兼容所有第三方棋谱格式，只优先支持 FEN、中文棋谱文本、CBF、PFC。

## 3. 总体决策

- App 内部核心格式使用 `.pfc`，本质是 JSON 棋谱树。
- 剪贴板复制局面使用完整 FEN 文本。
- 剪贴板复制棋谱使用中文 PGN 风格文本。
- 象棋桥 `.cbf` 作为主要导入格式，服务端或后台工具负责把 `.cbf` 转为 `.pfc`。
- `.pfc` 同时用于 App 本地保存和服务端下发。
- 当前线性 `_history` 需要升级为棋谱树，因为分支招法无法用单一数组稳定表示。

本设计把“App 内本地录谱”和“服务端订阅棋谱”使用同一种 `.pfc` 数据结构处理。这样用户自己下出来的棋谱、从剪贴板粘贴的棋谱、后台从 `.cbf` 转换下发的棋谱，最终都会落到同一套读取、保存和导航逻辑上。

## 4. 菜单入口设计

顶部菜单中保留一级菜单项：

```text
局面 & 棋谱 >
```

点击后打开二级菜单：

```text
编辑局面
复制局面
复制棋谱
粘贴 局面/棋谱
对局记录
打开棋谱
保存棋谱
```

第一版不做：

```text
打开外部棋谱
保存棋谱-另存为
保存到外部棋谱
复制 Web 动态棋谱
分享
复制到外部存储
```

这些可以作为后续功能继续扩展。

## 5. 剪贴板功能

### 5.1 复制局面

点击 `复制局面` 后，把当前局面复制到系统剪贴板。

格式使用完整 FEN：

```text
rnbakabr1/9/1c4nc1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C1N2/9/RNBAKAB1R w - - 4 3
```

App 当前内部只需要前两段：

```text
<board> <side-to-move>
```

但解析器应兼容 2 段和 6 段 FEN。写出到剪贴板时优先写完整 6 段，缺失计数信息时使用：

```text
- - 0 1
```

### 5.2 复制棋谱

点击 `复制棋谱` 后，把当前棋谱主线复制到系统剪贴板。

对外文本格式参考象棋桥：

```text
[FEN "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1"]
 1. 炮二平五
    马８进７
 2. 马二进三
    车９平８
 *
```

第一版复制主线即可。分支、注释可以暂不写入剪贴板文本，避免文本格式过早复杂化。内部 `.pfc` 仍保留完整分支和注释。

### 5.3 粘贴局面/棋谱

点击 `粘贴 局面/棋谱` 后：

1. 从系统剪贴板读取文本。
2. 弹出确认框：

```text
粘贴局面代码将丢失当前局面，确实要粘贴局面代码到当前棋盘吗
```

3. 用户点击确定后导入，点击取消不改动当前棋局。

粘贴内容识别顺序：

1. `.pfc` JSON 文本。
2. FEN 文本。
3. 中文棋谱文本，包含 `[FEN "..."]` 和中文招法。

第一版可以先完整支持 `.pfc` 和 FEN，中文棋谱文本解析可做基础版。中文招法反解析存在歧义时，应提示用户无法导入，不要猜测走法。

## 6. 本地棋谱管理

### 6.1 保存棋谱

点击 `保存棋谱`：

- 将当前棋谱树保存到 `已保存(Saved)` 分类。
- 默认文件名：

```text
对战 2026-06-06 22.20.10.pfc
```

- 已保存分类第一版不设置数量上限。

### 6.2 历史记录

点击 `重新开始` 时：

- 如果当前棋谱不是空棋谱，则自动保存到 `历史记录(History)`。
- 历史记录最多保留 50 条。
- 超过 50 条时删除最旧记录。

空棋谱定义：

- 只有起始节点，没有任何实际走法。

### 6.3 打开棋谱

`打开棋谱` 页面包含分类选择：

```text
已保存(Saved)
历史记录(History)
```

列表项展示：

```text
对战 2026-06-06 22.24.50.pfc        操作>
```

点击棋谱名称：

- 返回主界面。
- 加载该 `.pfc`。
- 棋盘切到 `currentNodeId` 对应局面。
- 底部切到 `导航` 页。
- 显示提示：`棋谱已经打开`。

点击 `操作>`：

```text
重命名
删除
```

第一版只做这两个操作。

## 7. 棋谱树模型

### 7.1 为什么必须用树

线性历史只能表示：

```text
root -> n1 -> n2 -> n3
```

但用户退回 `n1` 后走出新招，会形成：

```text
root
 └── n1
      ├── n2
      └── v1
```

这就是参考 App 中的 `分支招法`。因此核心模型必须是树，而不是单一 `_history` 数组。

### 7.2 节点关系

每个节点代表“一步走法后的局面”。根节点代表开始局面。

```text
root
 └── 炮二平五
      ├── 马８进７
      │    └── 马二进三
      └── 卒７进１
```

节点包含：

- 父节点。
- 子节点列表。
- 默认主线子节点。
- 走法编码。
- 走法中文。
- 走法前 FEN。
- 走法后 FEN。
- 注释。

### 7.3 默认分支规则

当一个节点有多个子节点：

- `mainChildId` 是默认下一步。
- 如果用户点击 `下一步`，默认走 `mainChildId`。
- 如果用户点击右侧分支招法，则切换到对应子节点。
- 如果导入 CBF，默认使用第一个出现的子节点作为 `mainChildId`。

### 7.4 手动变招规则

用户回退到旧节点后手动走棋：

1. 根据当前节点局面检查走法合法性。
2. 如果目标走法已存在于 `children` 中，切到已有子节点。
3. 如果目标走法不存在，创建新子节点。
4. 新节点作为该节点的一个分支，不覆盖原主线。

是否把新分支设为主线，第一版默认不自动修改。后续可以增加“设为主线”操作。

## 8. 导航页交互

导航页需要显示：

- 左侧主线走法。
- 当前步高亮。
- 右侧分支招法。
- 注释输入框。
- 播放、快退、上一步、下一步、快进按钮。

### 8.1 走棋自动记录

在棋盘上每成功走一步：

- 创建或切换棋谱节点。
- 导航页自动显示新招法。
- 当前节点移动到新节点。

### 8.2 上一步/下一步

`上一步`：

- currentNode 切到 parent。
- 棋盘恢复到 parent 的 `afterFen`。
- 导航页高亮 parent。

`下一步`：

- 如果当前节点有 `mainChildId`，切到主线子节点。
- 如果没有子节点，不动作。

### 8.3 分支招法

右侧显示当前节点的子节点列表。

如果当前节点只有一个子节点，也可以显示为普通下一步。

如果当前节点有多个子节点：

- 当前主线子节点高亮。
- 用户点击其他分支时，棋盘切到该分支局面。
- 棋盘临时显示该分支走法箭头。
- 只有点击分支招法时显示该箭头，不影响引擎分析箭头。

### 8.4 注释

注释绑定当前节点。

用户修改注释后：

- 写入当前节点 `comment`。
- 本地保存时进入 `.pfc`。
- 从 CBF 导入时，`CDATA` 写入对应节点 `comment`。

第一版可以在失焦或切换节点时保存注释，不需要每个字符都写磁盘。

## 9. PFC 格式设计

`.pfc` 是 App 内部和服务端下发格式。本质是 JSON。

### 9.1 顶层结构

```json
{
  "format": "pikafish.pfc",
  "pfcVersion": 1,
  "type": "xiangqi_game",
  "id": "local-uuid",
  "title": "对战 2026-06-06 22.20.10",
  "createdAt": "2026-06-06T22:20:10+08:00",
  "updatedAt": "2026-06-06T22:25:30+08:00",
  "source": {
    "kind": "manual",
    "originalFormat": null,
    "originalFileName": null
  },
  "initialFen": "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1",
  "rootNodeId": "root",
  "currentNodeId": "n4",
  "nodes": []
}
```

### 9.2 节点结构

```json
{
  "id": "n1",
  "parentId": "root",
  "ply": 1,
  "beforeFen": "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1",
  "afterFen": "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b - - 1 1",
  "moveUci": "h2f2",
  "moveCbf": "77-57",
  "moveText": "炮二平五",
  "comment": "",
  "children": ["n2", "v1"],
  "mainChildId": "n2",
  "importFlags": {
    "cbfBranch": false,
    "cbfEnd": false
  }
}
```

### 9.3 根节点

根节点没有走法：

```json
{
  "id": "root",
  "parentId": null,
  "ply": 0,
  "beforeFen": null,
  "afterFen": "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1",
  "moveUci": null,
  "moveCbf": null,
  "moveText": "开始",
  "comment": "",
  "children": ["n1"],
  "mainChildId": "n1",
  "importFlags": null
}
```

### 9.4 兼容性规则

读取 `.pfc` 时：

- 必须校验 `format == "pikafish.pfc"`。
- `pfcVersion == 1` 才按当前规则读取。
- 未知字段忽略，保证未来版本可以追加字段。
- 必填字段缺失时提示棋谱损坏。
- FEN 可为 2 段或 6 段，内部解析时兼容，写出时保留原始完整 FEN。

## 10. CBF 导入设计

### 10.1 CBF 文件特征

象棋桥导出的 `.cbf` 是 UTF-8 XML：

```xml
<ChineseChessRecord Version="1.0">
  <Head>
    <Name>无标题</Name>
    <DateCreated>2026-06-06 23:43:55</DateCreated>
    <DateModified>2026-06-06 23:44:16</DateModified>
    <ECCO>A51</ECCO>
    <FEN>...</FEN>
  </Head>
  <MoveList>
    <Move value="00-00" />
    <Move value="77-57" />
  </MoveList>
</ChineseChessRecord>
```

### 10.2 CBF 坐标转换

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

### 10.3 CBF 分支解析规则

CBF 的 `MoveList` 是深度优先展开的棋谱树。

解析算法：

```text
current = root
branchStack = []

for each Move:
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

这个规则已经用用户提供的 191 步长 CBF 样本模拟验证，所有招法来源格都有棋子，说明解析方向正确。

长 CBF 样本中的关键信息：

- `MoveCount = 191`。
- `branch="1"` 出现 29 次。
- `end="1"` 出现 30 次。
- 带 `CDATA` 注释的招法有 58 条。
- 至少存在一个父节点拥有 3 个候选分支。

这说明 CBF 不是简单主线格式，第一版如果要兼容用户后续上传的象棋桥课程棋谱，必须直接支持分支树。

### 10.4 CBF 注释

CBF 注释存于 `CDATA`：

```xml
<Move value="31-33"><![CDATA[中卒的重要性 红炮不卸的时候 黑车不会轻易离开卒林]]></Move>
```

导入到 PFC：

```json
{
  "moveCbf": "31-33",
  "comment": "中卒的重要性 红炮不卸的时候 黑车不会轻易离开卒林"
}
```

### 10.5 CBF 导入流程

1. 解析 XML。
2. 读取 `Head/FEN`。
3. 创建 PFC 根节点。
4. 遍历 `MoveList/Move`。
5. 跳过或特殊处理 `00-00` 起始占位。
6. 将 `value` 转为 UCI。
7. 根据当前局面生成中文招法。
8. 走子并生成 `afterFen`。
9. 使用 `branch/end` 算法建立树。
10. 将 `CDATA` 写入节点注释。
11. 保存 `moveCbf` 和 `importFlags` 供排查兼容问题。

## 11. 服务端订阅格式

后续服务端建议保存两类文件：

```text
original/
  lesson-001.cbf

pfc/
  lesson-001.pfc
```

后台上传流程：

```text
上传 .cbf
-> 服务端解析 XML
-> 转为 .pfc
-> 保存原始 .cbf
-> 保存转换后的 .pfc
-> App 下载 .pfc
```

App 不需要直接理解所有第三方格式，只需要稳定读取 `.pfc`。这样后续新增 `.cbr`、`.xqf`、`.pgn` 导入时，只改服务端或后台转换工具。

订阅棋谱建议额外保留服务端元数据，例如课程标题、作者、分类、封面、更新时间、下载权限和排序权重。但这些不写进第一版 `.pfc` 的核心节点结构，避免把业务订阅信息和棋谱本体耦合在一起。

## 12. 本地存储设计

棋谱内容可能较大，不建议长期只放 `SharedPreferences`。

推荐文件存储：

```text
appDocuments/
  records/
    saved/
      <record-id>.pfc
    history/
      <record-id>.pfc
    index.json
```

`index.json` 记录列表元数据：

```json
{
  "saved": [
    {
      "id": "record-id",
      "title": "对战 2026-06-06 22.20.10",
      "fileName": "record-id.pfc",
      "createdAt": "2026-06-06T22:20:10+08:00",
      "updatedAt": "2026-06-06T22:25:30+08:00"
    }
  ],
  "history": []
}
```

第一版如果为了少引依赖，也可以先用 `SharedPreferences` 保存小型 PFC JSON 字符串列表，但这会影响后续订阅棋谱和大注释棋谱。推荐直接做文件型 repository。

## 13. 模块边界

建议新增模块：

```text
features/
  game_record/
    domain/
      game_record.dart
      game_node.dart
      game_record_tree.dart
      cbf_move.dart
    data/
      pfc_codec.dart
      cbf_importer.dart
      game_record_repository.dart
      clipboard_record_codec.dart
    application/
      game_record_controller.dart
    presentation/
      game_record_library_screen.dart
      navigation_record_view.dart
      record_operation_sheet.dart
```

职责：

- `domain`：纯 Dart 模型、树操作、坐标转换。
- `data`：PFC 编解码、CBF 导入、本地文件存储、剪贴板文本生成。
- `application`：维护当前棋谱、当前节点、分支切换、注释更新。
- `presentation`：菜单、打开棋谱页、导航页 UI。

## 14. 测试计划

### 14.1 Domain 测试

- CBF 坐标转 UCI。
- UCI 转 CBF。
- 棋谱树添加主线。
- 回退后添加分支。
- 点击已有分支不重复创建节点。
- `mainChildId` 默认选择第一个子节点。

### 14.2 CBF 导入测试

使用用户提供的样本：

- 短 CBF：`测.cbf`
- 长 CBF：`中局-后手卒底炮对红边马11.cbf`

验证：

- 能读取 `Head/FEN`。
- 能读取注释。
- 能解析 191 步长棋谱。
- 用 branch/end 算法建树后没有非法空格走子。
- 至少一个节点有 3 个子分支。
- 导入后的主线可以导出中文棋谱文本。

### 14.3 PFC 测试

- PFC JSON round-trip。
- 缺失必填字段时报错。
- 未知字段被忽略。
- 2 段 FEN 和 6 段 FEN 均可读取。

### 14.4 UI 测试

- 菜单打开 `局面 & 棋谱` 二级菜单。
- 复制局面写入剪贴板。
- 复制棋谱写入中文棋谱文本。
- 粘贴 FEN 前显示确认框。
- 打开棋谱页切换 Saved/History。
- 重命名、删除操作可用。
- 打开棋谱后跳回主界面并切到导航页。
- 导航上一步/下一步高亮当前节点。
- 点击分支招法显示临时箭头。

## 15. 验收标准

第一版完成时，应满足：

1. App 菜单中 `局面 & 棋谱 >` 二级菜单可用。
2. 能复制当前 FEN 到系统剪贴板。
3. 能复制当前主线棋谱到系统剪贴板。
4. 能从剪贴板粘贴 FEN 并恢复局面。
5. 能保存当前棋谱到 `已保存`。
6. 点击重新开始时，当前非空棋谱进入 `历史记录`。
7. 历史记录最多保留 50 条。
8. 能打开已保存或历史棋谱。
9. 打开棋谱后导航页能浏览主线。
10. 退回旧节点后走新招，会创建分支。
11. 分支招法可点击，并在棋盘上显示临时箭头。
12. 当前节点注释可编辑并保存。
13. 能导入用户提供的 `.cbf` 长样本并生成 `.pfc`。

## 16. 风险与处理

### 16.1 中文招法反解析风险

中文招法反解析可能有歧义。第一版粘贴中文棋谱文本时，如果无法确定具体走法，应提示失败，不要猜测。

### 16.2 CBF 分支兼容风险

当前 branch/end 规律已通过用户样本验证，但仍应保留 `importFlags`，方便后续排查不同象棋桥版本的文件差异。

### 16.3 文件存储风险

大棋谱和订阅棋谱不适合长期放 SharedPreferences。第一版建议直接建立文件型 repository，避免后续迁移。

### 16.4 UI 复杂度风险

导航页、分支招法、注释、打开棋谱页同时做，UI 复杂度较高。实现时应先保证结构和功能跑通，视觉细节后续再对齐参考 App。

## 17. 待确认项

1. 已保存棋谱是否需要数量上限。当前建议不限。
2. 用户主动保存同一棋谱时，是覆盖原记录还是新建副本。当前建议如果当前棋谱已有 `id`，则覆盖；否则新建。
3. 历史记录中的棋谱被用户重命名后，是否自动转入已保存。当前建议不自动转入，只改历史记录名称。
4. `.cbf` 导入是在 App 内做，还是服务端先做。当前建议两边都可以复用同一套 Dart/TypeScript 规则，但第一版 App 内做更便于本地测试。
5. 剪贴板复制棋谱是否需要包含分支和注释。当前建议第一版只复制主线。
