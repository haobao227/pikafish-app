# Codex 项目规范（AGENTS.md）

## 目标

- 防止 Flutter 单 Widget、Node 单文件服务、单模块脚本膨胀。
- 强制移动端、服务端、协议、引擎适配层之间边界清晰。
- 优先交付可验证的端到端链路：Android App -> WebSocket -> Node 服务 -> Pikafish UCI -> 实时分析回传。
- 默认交付干净代码：不保留无用实现、无用引用、调试残留、临时文件或“新旧两套”并存实现。

## 项目结构约定

```text
apps/
  mobile/                     # Flutter App
    lib/
      app/
      core/
      features/
        board/
        analysis/
        positions/
        settings/
    test/
server/                       # Node.js + TypeScript 服务端
  src/
    config/
    protocol/
    gateway/
    sessions/
    engine/
    uci/
    utils/
  tests/
assets/                       # 用户提供的棋盘、棋子、mask 等素材
docs/
  superpowers/
    specs/
    plans/
```

## 通用代码规则

- 关键业务边界和复杂算法处使用中文注释说明意图，避免给显而易见的代码写空注释。
- 代码要清晰、直接、可测试；只实现当前阶段必要功能，避免过度抽象。
- 新增依赖必须有明确收益，并写入对应 package 配置。
- 禁止提交无用 import、变量、类型、组件、注释掉的旧代码、调试用日志、临时文件。
- 重构或替换实现时，不保留“新旧两套”并存；确认旧实现不需要时直接删除。
- 不要把用户提供的引擎 exe、NNUE 权重、私有 access key 提交进仓库；只提交示例配置和说明。

## Flutter 规则

### Widget / Screen 层

允许：

- 负责布局、组合子 Widget、绑定状态、处理简单 UI 事件。
- 调用 controller/notifier 暴露的状态与方法。
- 使用 `CustomPainter` 绘制棋盘叠加层、箭头和选中状态。

禁止：

- 在 Widget 中直接实现 UCI/FEN 解析、象棋规则、WebSocket 协议、文件存储等核心逻辑。
- 在单个 Widget 文件中堆大量私有函数；超过阈值必须拆分。
- 在 `build()` 中创建复杂对象、启动连接、执行 IO 或修改业务状态。

### Controller / Notifier 层

允许：

- 管理 UI 状态、连接状态、分析开关、选中棋子、当前 tab、错误提示。
- 将 UI 事件翻译为 domain/service 调用，例如 `startAnalysis()`、`pasteFen()`、`movePiece()`。
- 编排防抖、节流、自动重连、局面变化后重启分析等交互流程。

禁止：

- 直接实现复杂象棋规则、UCI parser 或服务端协议细节。
- 直接依赖 Flutter 视图上下文做核心逻辑。
- 直接写文件或网络请求；这些必须下沉到 repository/service。

### Domain 层

负责：

- `PositionState`、`Piece`、`Square`、`MoveLine`、`AnalysisState` 等核心模型。
- FEN 解析/生成、UCI 坐标转换、基本局面合法性检查。
- 走棋模式的象棋合法走法判断。

要求：

- Domain 层尽量保持纯 Dart，不依赖 Flutter UI。
- 规则和转换必须有单元测试。

### Data / Service 层

负责：

- WebSocket client、消息序列化/反序列化。
- 本地保存最近局面、收藏局面、服务器地址、access key、MultiPV 设置。
- 资源映射：将 `ra/rb/rc/rk/rn/rp/rr`、`ba/bb/bc/bk/bn/bp/br` 等素材映射到棋子模型。

## Node.js 服务端规则

### Realtime Gateway

- 只处理 WebSocket 连接、`hello` access key 校验、消息 schema 校验、连接生命周期。
- 不直接写 UCI 命令，不直接解析引擎 stdout。

### Session 层

- 管理每个连接的当前 FEN、分析开关、MultiPV、重启分析、释放资源。
- 局面变化时串行执行停止旧搜索和启动新搜索，避免命令交叉。

### EnginePool / EngineLease

- MVP 可一会话一进程，但接口必须保持可替换。
- 后续可替换成引擎池、排队器、限流器或 Go 调度服务，不能影响 App 协议。

### UCI Adapter

- 只负责启动提供的 Pikafish exe、写 stdin、读 stdout、解析 UCI 行。
- 引擎路径、工作目录、NNUE 路径、线程数、Hash 等必须来自配置。
- 不在代码中硬编码服务器私有路径或 access key。

### Protocol / Schema

- WebSocket 消息必须有显式类型定义和运行时校验。
- `analysis_update` 必须保留 UCI 调试字段，同时优先提供中文招法字段。

## 素材和引擎文件规则

- 棋盘、棋子、mask 素材由用户提供；仓库只维护资源引用、映射和使用说明。
- Pikafish exe 和 `pikafish.nnue` 由用户提供；服务端通过环境变量或配置引用。
- 示例配置可以提交，例如 `.env.example`；真实 `.env`、access key、服务器路径不要提交。
- 注意 Pikafish GPLv3 许可要求；后续分发引擎包时必须保留许可证和源码来源说明。

## 冗余与无用代码清理（强制）

- 如果能确认不需要，自行删除相关代码、文件、引用、样式、mock、依赖。
- 确认优先级：`rg` 全仓搜索 -> lint/typecheck/analyze -> test -> build/run -> 手动验证。
- 不确定是否可删时，不要“先留着以防万一”；先尽力验证，仍无法确认则在交付中列为“待确认可删项”。
- 只实现当前需求必要部分，避免“未来可能用到”的预留代码。

## 代码膨胀硬阈值

Flutter：

- 单个 Screen/Widget 文件建议不超过 220 行；超过必须拆 Widget、controller 或 painter。
- 单个 `build()` 方法建议不超过 80 行；超过必须拆子 Widget。
- 单个 `CustomPainter` 超过 220 行时，按棋盘、棋子、箭头、mask 职责拆分。
- 单个函数超过 100 行必须拆分。
- 单个 controller/notifier 超过 300 行必须按职责拆分。

Node：

- 单个服务端源码文件建议不超过 250 行；超过按 gateway/session/engine/uci/protocol 拆分。
- 单个函数超过 100 行必须拆分。
- UCI parser、aggregator、process adapter、WebSocket gateway 不得混在同一个文件。

## 测试与验证

Flutter：

- Domain 转换、FEN、UCI 坐标、合法走法、局面校验必须有 `flutter test` 覆盖。
- UI 改动至少运行 `flutter analyze`，关键交互需要 Android 真机或模拟器验证。

Node：

- Protocol schema、UCI parser、aggregator、session manager 必须有单元测试。
- UCI process adapter 必须用 fake engine 脚本做集成测试，再接真实 Pikafish。
- 服务端改动至少运行 `npm test` 和 `npm run typecheck`。

端到端：

- MVP 验收必须覆盖 Android 真机连接测试服务器、开启分析、收到多候选线路、走棋后自动重启分析、停止分析、本地保存局面。

## 交付要求

Codex 最终输出必须包含：

- 变更摘要：做了什么、为什么。
- 影响范围：哪些 App/Server/Docs 模块。
- 文件列表：新增、修改、删除。
- 清理项：删除了哪些无用代码/引用/文件/依赖，为什么可以删。
- 验证步骤：运行了哪些命令，结果是什么；如果无法运行要说明原因。
- 风险点：如有。
- 待确认项：如素材路径、服务器 OS、真实 exe 名称、NNUE 路径等。
- 下一步建议。

## 编码与防乱码（强制）

- 所有源码和文档文件（`.dart`、`.ts`、`.js`、`.json`、`.yaml`、`.md`）必须使用 UTF-8，建议 UTF-8 without BOM。
- 禁止使用 GBK/ANSI/UTF-16 保存上述文件。
- 终端或脚本写文件时必须显式指定 UTF-8；PowerShell 写入时使用 `-Encoding utf8`。
- 发现中文变成乱码或出现 Unicode replacement character 时，先停止业务修改，修复编码后再继续。
- 提交前做乱码检查：`rg -n "\x{FFFD}" .`，命中必须修复。

## Superpowers Workflow

- 自动选择匹配的 Superpowers workflow skills，即使用户没有显式点名。
- 需求不清、设计取舍、跨模块流程、大改动前使用 `brainstorming`。
- 多步骤实现前使用 `writing-plans`，并按已确认计划执行。
- 遇到 bug、运行异常、测试失败、联调问题时使用 `systematic-debugging`，先收集证据再修改。
- 非平凡改动完成前使用 `requesting-code-review`。
- 报告完成前使用 `verification-before-completion`，提供本项目相关验证证据。
- 项目规则和用户明确要求优先于通用 workflow。
