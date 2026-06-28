# 真机 UI 密度微调实现计划

> **执行说明：** 本计划按 Task 分段实现，每个 Task 完成后先跑对应测试，再进入下一项。

**目标：** 调整真机主界面的工具栏、04_wood2 棋盘尺寸、分析区密度和开屏加载页，让视觉更接近参考 App。

**实现思路：** 将可复用视觉参数下沉到现有 Flutter 组件：工具栏尺寸在 `analysis_toolbar.dart`，棋盘主题比例在 `board_theme.dart`，主界面布局在 `pikafish_app.dart`，分析列表密度在 `analysis_panel.dart` 和 `move_line_tile.dart`。开屏页作为 App 启动前的轻量 Stateful 页面，不改变现有业务控制器。

**技术栈：** Flutter / Dart，现有 `flutter_test`、`flutter analyze`。

---

### Task 1: 04_wood2 棋盘和工具栏密度

**文件：**
- 修改：`apps/mobile/lib/features/analysis/presentation/analysis_toolbar.dart`
- 修改：`apps/mobile/lib/features/board/domain/board_theme.dart`
- 修改：`apps/mobile/lib/app/pikafish_app.dart`
- 测试：`apps/mobile/test/board/board_painter_test.dart`

- [x] Step 1: 添加 wood2 布局参数测试，确认主题尺寸更贴边且棋子比例不小于调整前。
- [x] Step 2: 运行指定测试，确认新期望在旧参数下失败。
- [x] Step 3: 缩小工具栏按钮和图标，压缩 AppBar 高度；调大 wood2 视觉占比，并减少主界面棋盘外边距。
- [x] Step 4: 运行测试和 `flutter analyze`。

### Task 2: 分析区去线和压缩间距

**文件：**
- 修改：`apps/mobile/lib/features/analysis/presentation/analysis_panel.dart`
- 修改：`apps/mobile/lib/features/analysis/presentation/thinking_analysis_view.dart`
- 修改：`apps/mobile/lib/features/analysis/presentation/move_line_tile.dart`
- 测试：`apps/mobile/test/analysis/analysis_panel_test.dart`

- [x] Step 1: 添加 widget 测试，确认招法卡片不再绘制底部分割线。
- [x] Step 2: 运行指定测试，确认旧实现失败。
- [x] Step 3: 去掉 Panel 顶部分割线和 MoveLineTile 底部分割线，收紧状态栏、Tab、招法列表间距。
- [x] Step 4: 运行测试和 `flutter analyze`。

### Task 3: 开屏加载页

**文件：**
- 新建：`apps/mobile/lib/features/splash/presentation/splash_screen.dart`
- 修改：`apps/mobile/lib/app/pikafish_app.dart`
- 修改：`apps/mobile/lib/main.dart`
- 测试：`apps/mobile/test/splash/splash_screen_test.dart`

- [x] Step 1: 添加 widget 测试，确认显示“小鱼象棋”和“正在加载”。
- [x] Step 2: 运行指定测试，确认新组件尚不存在导致失败。
- [x] Step 3: 实现轻量 SplashScreen，并在 App 首页外包一层短暂过渡。
- [x] Step 4: 运行 splash 测试、全量 Flutter 测试和 `flutter analyze`。

### Task 4: 虚拟机 UI 二次微调

**文件：**
- 修改：`apps/mobile/lib/features/analysis/presentation/analysis_toolbar.dart`
- 修改：`apps/mobile/lib/features/analysis/presentation/thinking_analysis_view.dart`
- 修改：`apps/mobile/lib/features/analysis/presentation/move_line_tile.dart`
- 修改：`apps/mobile/lib/app/pikafish_app.dart`
- 测试：`apps/mobile/test/widget_test.dart`
- 测试：`apps/mobile/test/analysis/analysis_panel_test.dart`

- [x] Step 1: 添加工具栏首尾贴近屏幕、wood2 棋盘视觉放大、3 条候选招完整显示的回归测试。
- [x] Step 2: 运行对应测试，确认旧布局存在尾部空白、列表裁切和 wood2 未放大的失败点。
- [x] Step 3: 工具栏改为有界宽度内均分，按钮尺寸从 36 收到 34，图标从 26 收到 24。
- [x] Step 4: 调整候选招列表高度和单条候选内部行距，使 3 条候选可完整显示且不显得拥挤。
- [x] Step 5: 对 `04_wood2` 主界面棋盘做视觉放大裁切，棋子、箭头、选中框随棋盘同步缩放。
- [x] Step 6: 运行对应测试、`flutter analyze` 和全量 `flutter test`。
