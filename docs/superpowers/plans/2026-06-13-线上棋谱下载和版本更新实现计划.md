# 线上订阅棋谱下载体验和版本机制实现计划

> **给后续执行者的说明：** 执行本计划时，推荐使用 `superpowers:subagent-driven-development`，也可以使用 `superpowers:executing-plans`。请按任务逐项执行，每个任务完成后运行对应测试并提交。

**目标：** 给 App 端线上订阅棋谱补上下载状态、重复下载拦截、版本更新、更新覆盖提醒和加载失败重试。

**架构：** 新增一个纯领域层状态判断模块，用线上棋谱 `OnlineRecordSummary` 和本地已保存 `GameRecord` 的订阅元数据进行比较。订阅弹窗只负责加载列表、展示状态、更新确认并返回下载/更新请求；主界面继续负责真正下载 `.pfc` 并保存到本地。

**技术栈：** Flutter、Dart 3.12、`flutter_test`、现有 `OnlineRecordRepository`、`GameRecordController` 和 `.pfc` 棋谱元数据。

---

## 文件结构

- 新增 `apps/mobile/lib/features/game_record/domain/online_record_download_state.dart`
  - 定义 `OnlineRecordDownloadAction`、`OnlineRecordDownloadStateKind`、`OnlineRecordDownloadState`、`OnlineRecordDownloadRequest`。
  - 提供 `resolveOnlineRecordDownloadState`，用于纯函数判断线上棋谱在本机的下载状态。
- 新增 `apps/mobile/test/game_record/online_record_download_state_test.dart`
  - 覆盖“已锁定、未下载、已下载、可更新”四类规则。
- 修改 `apps/mobile/lib/features/game_record/presentation/online_record_subscription_dialog.dart`
  - 返回 `OnlineRecordDownloadRequest?`，不再直接返回 `OnlineRecordSummary?`。
  - 接收本地 `savedRecords`。
  - 展示下载状态，禁止同版本重复下载。
  - 更新前弹窗提醒覆盖本地修改。
  - 分类和棋谱列表加载失败时显示重试入口。
- 修改 `apps/mobile/test/game_record/online_record_subscription_dialog_test.dart`
  - 更新现有测试的返回类型。
  - 增加“已下载、可更新、确认更新、取消更新、加载失败重试”测试。
- 修改 `apps/mobile/lib/app/pikafish_app.dart`
  - 调用订阅弹窗时传入 `savedRecords`。
  - 根据请求类型显示“棋谱已保存”或“棋谱已更新”。
- 修改 `apps/mobile/test/game_record/game_record_app_integration_test.dart`
  - 覆盖同版本不重复下载。
  - 覆盖线上高版本更新后覆盖本地同一条记录。
- 修改 `plan.md`
  - 标记本阶段完成项。
  - 保留后续扩展项。

---

## 任务 1：新增下载状态模型

**文件：**

- 新增：`D:\js\pikafish_app\apps\mobile\lib\features\game_record\domain\online_record_download_state.dart`
- 新增：`D:\js\pikafish_app\apps\mobile\test\game_record\online_record_download_state_test.dart`

### 步骤 1：先写失败测试

创建 `D:\js\pikafish_app\apps\mobile\test\game_record\online_record_download_state_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record_download_state.dart';

void main() {
  final now = DateTime.parse('2026-06-13T12:00:00+08:00');

  test('locked online record cannot be downloaded', () {
    final state = resolveOnlineRecordDownloadState(
      record: _summary(id: 'remote-1', version: 1, locked: true),
      savedRecords: const [],
    );

    expect(state.kind, OnlineRecordDownloadStateKind.locked);
    expect(state.action, isNull);
    expect(state.canSubmit, isFalse);
    expect(state.primaryLabel, '已锁定');
  });

  test('record without local copy is downloadable', () {
    final state = resolveOnlineRecordDownloadState(
      record: _summary(id: 'remote-1', version: 1),
      savedRecords: const [],
    );

    expect(state.kind, OnlineRecordDownloadStateKind.notDownloaded);
    expect(state.action, OnlineRecordDownloadAction.download);
    expect(state.canSubmit, isTrue);
    expect(state.primaryLabel, '下载');
  });

  test('same version local copy is already downloaded', () {
    final state = resolveOnlineRecordDownloadState(
      record: _summary(id: 'remote-1', version: 2),
      savedRecords: [
        _saved(remoteRecordId: 'remote-1', remoteVersion: 2, now: now),
      ],
    );

    expect(state.kind, OnlineRecordDownloadStateKind.downloaded);
    expect(state.localVersion, 2);
    expect(state.action, isNull);
    expect(state.canSubmit, isFalse);
    expect(state.primaryLabel, '已下载');
  });

  test('lower online version is treated as already downloaded', () {
    final state = resolveOnlineRecordDownloadState(
      record: _summary(id: 'remote-1', version: 1),
      savedRecords: [
        _saved(remoteRecordId: 'remote-1', remoteVersion: 2, now: now),
      ],
    );

    expect(state.kind, OnlineRecordDownloadStateKind.downloaded);
    expect(state.localVersion, 2);
    expect(state.action, isNull);
    expect(state.canSubmit, isFalse);
  });

  test('higher online version is updateable', () {
    final state = resolveOnlineRecordDownloadState(
      record: _summary(id: 'remote-1', version: 3),
      savedRecords: [
        _saved(remoteRecordId: 'remote-1', remoteVersion: 2, now: now),
      ],
    );

    expect(state.kind, OnlineRecordDownloadStateKind.updateAvailable);
    expect(state.localVersion, 2);
    expect(state.action, OnlineRecordDownloadAction.update);
    expect(state.canSubmit, isTrue);
    expect(state.primaryLabel, '更新');
  });
}

OnlineRecordSummary _summary({
  required String id,
  required int version,
  bool locked = false,
}) {
  return OnlineRecordSummary(
    id: id,
    categoryId: 'cat-1',
    title: '测试棋谱',
    fileName: '测试棋谱.pfc',
    version: version,
    checksum: 'sha256:$id-v$version',
    sizeBytes: 1024,
    accessTier: locked ? 'paid' : 'free',
    entitlementKey: locked ? 'paid-library' : null,
    locked: locked,
    updatedAt: DateTime.parse('2026-06-13T12:00:00+08:00'),
  );
}

GameRecord _saved({
  required String remoteRecordId,
  required int remoteVersion,
  required DateTime now,
}) {
  return GameRecord(
    id: 'local-$remoteRecordId',
    title: '本地棋谱',
    createdAt: now,
    updatedAt: now,
    initialFen:
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
    rootNodeId: 'root',
    currentNodeId: 'root',
    nodes: const {},
    source: 'subscription',
    remoteRecordId: remoteRecordId,
    remoteCategoryId: 'cat-1',
    remoteVersion: remoteVersion,
    remoteChecksum: 'sha256:$remoteRecordId-v$remoteVersion',
    downloadedAt: now,
  );
}
```

### 步骤 2：运行测试，确认当前失败

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart
```

预期：失败，因为 `online_record_download_state.dart` 还不存在。

### 步骤 3：实现状态模型

创建 `D:\js\pikafish_app\apps\mobile\lib\features\game_record\domain\online_record_download_state.dart`：

```dart
import 'game_record.dart';
import 'online_record.dart';

enum OnlineRecordDownloadAction { download, update }

enum OnlineRecordDownloadStateKind {
  notDownloaded,
  downloaded,
  updateAvailable,
  locked,
}

class OnlineRecordDownloadState {
  const OnlineRecordDownloadState._({
    required this.kind,
    required this.primaryLabel,
    required this.description,
    this.action,
    this.localVersion,
  });

  const OnlineRecordDownloadState.notDownloaded()
    : this._(
        kind: OnlineRecordDownloadStateKind.notDownloaded,
        primaryLabel: '下载',
        description: '未下载',
        action: OnlineRecordDownloadAction.download,
      );

  factory OnlineRecordDownloadState.downloaded({required int localVersion}) {
    return OnlineRecordDownloadState._(
      kind: OnlineRecordDownloadStateKind.downloaded,
      primaryLabel: '已下载',
      description: '已下载 v$localVersion',
      localVersion: localVersion,
    );
  }

  factory OnlineRecordDownloadState.updateAvailable({
    required int localVersion,
    required int onlineVersion,
  }) {
    return OnlineRecordDownloadState._(
      kind: OnlineRecordDownloadStateKind.updateAvailable,
      primaryLabel: '更新',
      description: '可更新 v$localVersion -> v$onlineVersion',
      action: OnlineRecordDownloadAction.update,
      localVersion: localVersion,
    );
  }

  const OnlineRecordDownloadState.locked()
    : this._(
        kind: OnlineRecordDownloadStateKind.locked,
        primaryLabel: '已锁定',
        description: '已锁定',
      );

  final OnlineRecordDownloadStateKind kind;
  final OnlineRecordDownloadAction? action;
  final String primaryLabel;
  final String description;
  final int? localVersion;

  bool get canSubmit => action != null;
}

class OnlineRecordDownloadRequest {
  const OnlineRecordDownloadRequest({
    required this.record,
    required this.action,
  });

  final OnlineRecordSummary record;
  final OnlineRecordDownloadAction action;

  bool get isUpdate => action == OnlineRecordDownloadAction.update;
}

OnlineRecordDownloadState resolveOnlineRecordDownloadState({
  required OnlineRecordSummary record,
  required Iterable<GameRecord> savedRecords,
}) {
  if (record.locked) {
    return const OnlineRecordDownloadState.locked();
  }

  final localRecord = savedRecords
      .where((savedRecord) => savedRecord.remoteRecordId == record.id)
      .firstOrNull;
  if (localRecord == null) {
    return const OnlineRecordDownloadState.notDownloaded();
  }

  final localVersion = localRecord.remoteVersion ?? 0;
  if (record.version > localVersion) {
    return OnlineRecordDownloadState.updateAvailable(
      localVersion: localVersion,
      onlineVersion: record.version,
    );
  }

  return OnlineRecordDownloadState.downloaded(localVersion: localVersion);
}
```

### 步骤 4：再次运行测试

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart
```

预期：通过。

### 步骤 5：提交任务 1

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/features/game_record/domain/online_record_download_state.dart apps/mobile/test/game_record/online_record_download_state_test.dart
git commit -m "新增线上棋谱下载状态模型"
```

---

## 任务 2：订阅弹窗接入下载状态和更新确认

**文件：**

- 修改：`D:\js\pikafish_app\apps\mobile\lib\features\game_record\presentation\online_record_subscription_dialog.dart`
- 修改：`D:\js\pikafish_app\apps\mobile\test\game_record\online_record_subscription_dialog_test.dart`

### 步骤 1：更新弹窗测试的返回类型

在 `online_record_subscription_dialog_test.dart` 中添加导入：

```dart
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record_download_state.dart';
```

将 `_pumpHost` 改成：

```dart
Future<void> _pumpHost(
  WidgetTester tester, {
  ValueChanged<OnlineRecordDownloadRequest>? onSelected,
  OnlineRecordRepository? repository,
  List<GameRecord> savedRecords = const [],
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                final request = await showOnlineRecordSubscriptionDialog(
                  context: context,
                  repository: repository ?? MockOnlineRecordRepository(),
                  savedRecords: savedRecords,
                );
                if (request != null) {
                  onSelected?.call(request);
                }
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    ),
  );
}
```

将原来“返回选中棋谱”的测试改成：

```dart
testWidgets('returns selected record when downloading', (tester) async {
  OnlineRecordDownloadRequest? selected;
  await _pumpHost(
    tester,
    onSelected: (request) {
      selected = request;
    },
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('\u4e94\u516d\u70ae\u70ae8\u8fdb4\u53d8'));
  await tester.pump();
  await tester.tap(find.text('\u4e0b\u8f7d'));
  await tester.pumpAndSettle();

  expect(selected?.record.id, 'rec-wuliupao-001');
  expect(selected?.action, OnlineRecordDownloadAction.download);
});
```

### 步骤 2：增加已下载和更新确认测试

追加以下测试：

```dart
testWidgets('already downloaded record cannot be downloaded again', (
  tester,
) async {
  OnlineRecordDownloadRequest? selected;
  await _pumpHost(
    tester,
    savedRecords: [
      _savedSubscription(remoteRecordId: 'rec-wuliupao-001', remoteVersion: 1),
    ],
    onSelected: (request) {
      selected = request;
    },
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('\u4e94\u516d\u70ae\u70ae8\u8fdb4\u53d8'));
  await tester.pump();

  expect(find.text('已下载 v1'), findsOneWidget);
  expect(find.text('已下载'), findsOneWidget);

  await tester.tap(find.text('已下载'));
  await tester.pump();

  expect(find.text('棋谱已下载'), findsOneWidget);
  expect(selected, isNull);
});

testWidgets('update can be canceled before returning a request', (
  tester,
) async {
  OnlineRecordDownloadRequest? selected;
  await _pumpHost(
    tester,
    repository: _VersionedOnlineRecordRepository(version: 2),
    savedRecords: [
      _savedSubscription(remoteRecordId: 'rec-wuliupao-001', remoteVersion: 1),
    ],
    onSelected: (request) {
      selected = request;
    },
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('测试分类'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('测试棋谱'));
  await tester.pump();
  await tester.tap(find.text('更新'));
  await tester.pumpAndSettle();

  expect(find.text('更新棋谱'), findsOneWidget);
  expect(find.textContaining('更新会覆盖本地已保存的这份订阅棋谱'), findsOneWidget);

  await tester.tap(find.text('取消'));
  await tester.pumpAndSettle();

  expect(selected, isNull);
  expect(find.text('测试棋谱'), findsOneWidget);
});

testWidgets('update confirmation returns update request', (tester) async {
  OnlineRecordDownloadRequest? selected;
  await _pumpHost(
    tester,
    repository: _VersionedOnlineRecordRepository(version: 2),
    savedRecords: [
      _savedSubscription(remoteRecordId: 'rec-wuliupao-001', remoteVersion: 1),
    ],
    onSelected: (request) {
      selected = request;
    },
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('测试分类'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('测试棋谱'));
  await tester.pump();
  await tester.tap(find.text('更新'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('更新').last);
  await tester.pumpAndSettle();

  expect(selected?.record.id, 'rec-wuliupao-001');
  expect(selected?.action, OnlineRecordDownloadAction.update);
});
```

在测试文件底部添加辅助对象：

```dart
GameRecord _savedSubscription({
  required String remoteRecordId,
  required int remoteVersion,
}) {
  final now = DateTime.parse('2026-06-13T12:00:00+08:00');
  return GameRecord(
    id: 'local-$remoteRecordId',
    title: '本地订阅棋谱',
    createdAt: now,
    updatedAt: now,
    initialFen:
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
    rootNodeId: 'root',
    currentNodeId: 'root',
    nodes: const {},
    source: 'subscription',
    remoteRecordId: remoteRecordId,
    remoteCategoryId: 'cat-test',
    remoteVersion: remoteVersion,
    remoteChecksum: 'sha256:$remoteRecordId-v$remoteVersion',
    downloadedAt: now,
  );
}

class _VersionedOnlineRecordRepository implements OnlineRecordRepository {
  _VersionedOnlineRecordRepository({required this.version});

  final int version;
  final _updatedAt = DateTime.parse('2026-06-13T12:00:00+08:00');

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    return [
      OnlineRecordCategory(
        id: 'cat-test',
        title: '测试分类',
        sortOrder: 10,
        recordCount: 1,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        updatedAt: _updatedAt,
      ),
    ];
  }

  @override
  Future<List<OnlineRecordSummary>> loadRecords(String categoryId) async {
    return [
      OnlineRecordSummary(
        id: 'rec-wuliupao-001',
        categoryId: categoryId,
        title: '测试棋谱',
        fileName: '测试棋谱.pfc',
        version: version,
        checksum: 'sha256:rec-wuliupao-001-v$version',
        sizeBytes: 4096,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        updatedAt: _updatedAt,
      ),
    ];
  }

  @override
  Future<GameRecord> downloadRecord(String recordId) {
    throw UnimplementedError('Dialog tests do not download records.');
  }
}
```

### 步骤 3：运行测试，确认当前失败

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

预期：失败，因为弹窗还没有接入新返回类型和更新确认。

### 步骤 4：修改弹窗签名和状态判断

在 `online_record_subscription_dialog.dart` 顶部增加：

```dart
import '../domain/game_record.dart';
import '../domain/online_record_download_state.dart';
```

将 `showOnlineRecordSubscriptionDialog` 和 `OnlineRecordSubscriptionDialog` 改成：

```dart
Future<OnlineRecordDownloadRequest?> showOnlineRecordSubscriptionDialog({
  required BuildContext context,
  required OnlineRecordRepository repository,
  List<GameRecord> savedRecords = const [],
}) {
  return showDialog<OnlineRecordDownloadRequest>(
    context: context,
    builder: (context) {
      return OnlineRecordSubscriptionDialog(
        repository: repository,
        savedRecords: savedRecords,
      );
    },
  );
}

class OnlineRecordSubscriptionDialog extends StatefulWidget {
  const OnlineRecordSubscriptionDialog({
    super.key,
    required this.repository,
    this.savedRecords = const [],
  });

  final OnlineRecordRepository repository;
  final List<GameRecord> savedRecords;
```

在 `_OnlineRecordSubscriptionDialogState` 内增加：

```dart
OnlineRecordDownloadState _downloadStateFor(OnlineRecordSummary record) {
  return resolveOnlineRecordDownloadState(
    record: record,
    savedRecords: widget.savedRecords,
  );
}
```

### 步骤 5：棋谱列表展示下载状态

在棋谱 `ListTile` 构建处加入：

```dart
final downloadState = _downloadStateFor(record);
```

并将 `subtitle` 改成：

```dart
subtitle: Text(
  'v${record.version} · ${_formatSize(record.sizeBytes)} · ${downloadState.description}',
),
```

### 步骤 6：底部主按钮文案动态变化

增加：

```dart
String get _primaryActionLabel {
  final record = _selectedRecord;
  if (record == null) {
    return '下载';
  }
  return _downloadStateFor(record).primaryLabel;
}
```

将棋谱页 actions 改成：

```dart
return [
  TextButton(onPressed: _downloadSelected, child: Text(_primaryActionLabel)),
  TextButton(onPressed: _showSelectedInfo, child: const Text('信息')),
  TextButton(
    onPressed: () => Navigator.of(context).pop(),
    child: const Text('取消'),
  ),
];
```

### 步骤 7：实现重复下载拦截和更新确认

将 `_downloadSelected` 改成异步方法：

```dart
Future<void> _downloadSelected() async {
  final record = _selectedRecord;
  if (record == null) {
    setState(() => _message = '请选择棋谱');
    return;
  }

  final downloadState = _downloadStateFor(record);
  final action = downloadState.action;
  if (action == null) {
    setState(() {
      _message = downloadState.kind == OnlineRecordDownloadStateKind.downloaded
          ? '棋谱已下载'
          : '棋谱不可下载';
    });
    return;
  }

  if (action == OnlineRecordDownloadAction.update) {
    final confirmed = await _confirmUpdate();
    if (!mounted || !confirmed) {
      return;
    }
  }

  Navigator.of(context).pop(
    OnlineRecordDownloadRequest(record: record, action: action),
  );
}
```

新增确认弹窗：

```dart
Future<bool> _confirmUpdate() async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('更新棋谱'),
        content: const Text(
          '更新会覆盖本地已保存的这份订阅棋谱，包括你本地修改过的招法和注释。确定要更新吗？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('更新'),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
```

### 步骤 8：运行弹窗测试

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

预期：通过。

### 步骤 9：提交任务 2

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/features/game_record/presentation/online_record_subscription_dialog.dart apps/mobile/test/game_record/online_record_subscription_dialog_test.dart
git commit -m "订阅弹窗接入下载状态"
```

---

## 任务 3：订阅弹窗增加加载失败和重试 UI

**文件：**

- 修改：`D:\js\pikafish_app\apps\mobile\lib\features\game_record\presentation\online_record_subscription_dialog.dart`
- 修改：`D:\js\pikafish_app\apps\mobile\test\game_record\online_record_subscription_dialog_test.dart`

### 步骤 1：增加分类和棋谱列表加载失败测试

在 `online_record_subscription_dialog_test.dart` 追加：

```dart
testWidgets('category loading failure can be retried', (tester) async {
  await _pumpHost(
    tester,
    repository: _FlakyOnlineRecordRepository(failCategoryLoads: 1),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();

  expect(find.text('加载失败'), findsOneWidget);
  expect(find.text('重试'), findsOneWidget);

  await tester.tap(find.text('重试'));
  await tester.pumpAndSettle();

  expect(find.text('测试分类'), findsOneWidget);
});

testWidgets('record loading failure can be retried', (tester) async {
  await _pumpHost(
    tester,
    repository: _FlakyOnlineRecordRepository(failRecordLoads: 1),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('测试分类'));
  await tester.pumpAndSettle();

  expect(find.text('加载失败'), findsOneWidget);
  expect(find.text('重试'), findsOneWidget);
  expect(find.text('返回'), findsOneWidget);

  await tester.tap(find.text('重试'));
  await tester.pumpAndSettle();

  expect(find.text('测试棋谱'), findsOneWidget);
});
```

添加辅助仓库：

```dart
class _FlakyOnlineRecordRepository extends _VersionedOnlineRecordRepository {
  _FlakyOnlineRecordRepository({
    this.failCategoryLoads = 0,
    this.failRecordLoads = 0,
  }) : super(version: 1);

  int failCategoryLoads;
  int failRecordLoads;

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    if (failCategoryLoads > 0) {
      failCategoryLoads -= 1;
      throw StateError('category load failed');
    }
    return super.loadCategories();
  }

  @override
  Future<List<OnlineRecordSummary>> loadRecords(String categoryId) async {
    if (failRecordLoads > 0) {
      failRecordLoads -= 1;
      throw StateError('record load failed');
    }
    return super.loadRecords(categoryId);
  }
}
```

### 步骤 2：运行测试，确认当前失败

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

预期：失败，因为当前加载异常会直接冒出，没有失败页面。

### 步骤 3：弹窗增加加载失败状态

在弹窗 state 中添加：

```dart
String? _loadError;
```

在 `_buildBody` 中，加载中判断之后、分类/棋谱列表判断之前加入：

```dart
if (_loadError != null) {
  return _LoadFailureView(
    message: _loadError!,
    onRetry: _showingCategories
        ? _loadCategories
        : () async {
            final category = _category;
            if (category != null) {
              await _openCategory(category);
            }
          },
    onBack: _showingCategories ? null : _backToCategories,
  );
}
```

在文件底部新增失败视图：

```dart
class _LoadFailureView extends StatelessWidget {
  const _LoadFailureView({
    required this.message,
    required this.onRetry,
    this.onBack,
  });

  final String message;
  final Future<void> Function() onRetry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 8),
          const Text('加载失败'),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              if (onBack != null)
                OutlinedButton(onPressed: onBack, child: const Text('返回')),
              FilledButton(
                onPressed: () async {
                  await onRetry();
                },
                child: const Text('重试'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
```

### 步骤 4：捕获加载异常

将 `_loadCategories` 改成：

```dart
Future<void> _loadCategories() async {
  setState(() {
    _loading = true;
    _loadError = null;
    _message = null;
  });

  try {
    final categories = await widget.repository.loadCategories();
    if (!mounted) {
      return;
    }
    setState(() {
      _categories = categories;
      _loading = false;
    });
  } catch (_) {
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _loadError = '无法读取线上分类，请检查网络或服务器。';
    });
  }
}
```

在 `_openCategory` 的初始 `setState` 中清空 `_loadError`，然后将 `loadRecords` 包起来：

```dart
try {
  final records = await widget.repository.loadRecords(category.id);
  if (!mounted) {
    return;
  }
  setState(() {
    _records = records;
    _loading = false;
  });
} catch (_) {
  if (!mounted) {
    return;
  }
  setState(() {
    _records = const [];
    _loading = false;
    _loadError = '无法读取分类下的棋谱，请稍后重试。';
  });
}
```

在 `_backToCategories` 中清空 `_loadError`。

### 步骤 5：运行弹窗测试

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

预期：通过。

### 步骤 6：提交任务 3

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/features/game_record/presentation/online_record_subscription_dialog.dart apps/mobile/test/game_record/online_record_subscription_dialog_test.dart
git commit -m "订阅弹窗增加加载重试"
```

---

## 任务 4：主界面接入下载/更新请求

**文件：**

- 修改：`D:\js\pikafish_app\apps\mobile\lib\app\pikafish_app.dart`
- 修改：`D:\js\pikafish_app\apps\mobile\test\game_record\game_record_app_integration_test.dart`

### 步骤 1：增加同版本不重复下载的集成测试

在 `game_record_app_integration_test.dart` 追加：

```dart
testWidgets('online subscription does not download same version twice', (
  tester,
) async {
  await tester.binding.setSurfaceSize(const Size(540, 1200));
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });
  final memoryController = GameRecordController(
    repository: _MemoryGameRecordRepository(),
    initialPosition: FenCodec.parse(pikafishStartingFen),
  );
  await memoryController.load();
  addTearDown(memoryController.dispose);
  await memoryController.saveDownloadedSubscription(
    _subscriptionRecord(remoteRecordId: 'rec-versioned-001', version: 1),
  );
  final repository = _VersionedDownloadRepository(version: 1);

  await tester.pumpWidget(
    PikafishApp(
      gameRecordController: memoryController,
      onlineRecordRepository: repository,
    ),
  );
  await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('\u7ebf\u4e0a\u8ba2\u9605'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('版本测试分类'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('版本测试棋谱'));
  await tester.pump();
  await tester.tap(find.text('已下载'));
  await tester.pump();

  expect(repository.downloadCount, 0);
  expect(memoryController.state.savedRecords, hasLength(1));
  expect(find.text('棋谱已下载'), findsOneWidget);
});
```

### 步骤 2：增加高版本更新覆盖测试

追加：

```dart
testWidgets('online subscription updates existing saved subscription', (
  tester,
) async {
  await tester.binding.setSurfaceSize(const Size(540, 1200));
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });
  final memoryController = GameRecordController(
    repository: _MemoryGameRecordRepository(),
    initialPosition: FenCodec.parse(pikafishStartingFen),
  );
  await memoryController.load();
  addTearDown(memoryController.dispose);
  await memoryController.saveDownloadedSubscription(
    _subscriptionRecord(remoteRecordId: 'rec-versioned-001', version: 1),
  );
  final repository = _VersionedDownloadRepository(version: 2);

  await tester.pumpWidget(
    PikafishApp(
      gameRecordController: memoryController,
      onlineRecordRepository: repository,
    ),
  );
  await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('\u7ebf\u4e0a\u8ba2\u9605'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('版本测试分类'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('版本测试棋谱'));
  await tester.pump();
  await tester.tap(find.text('更新'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('更新').last);
  await tester.pumpAndSettle();
  await _waitForCondition(
    tester,
    () => memoryController.state.savedRecords.single.remoteVersion == 2,
  );

  expect(repository.downloadCount, 1);
  expect(memoryController.state.savedRecords, hasLength(1));
  expect(
    memoryController.state.savedRecords.single.remoteRecordId,
    'rec-versioned-001',
  );
  expect(memoryController.state.savedRecords.single.remoteVersion, 2);
  expect(find.text('棋谱已更新'), findsOneWidget);
});
```

在文件顶部补充导入：

```dart
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
```

在文件底部添加辅助方法和仓库：

```dart
GameRecord _subscriptionRecord({
  required String remoteRecordId,
  required int version,
}) {
  final now = DateTime.parse('2026-06-13T12:00:00+08:00');
  final tree = GameRecordTree.initial(FenCodec.parse(pikafishStartingFen))
      .addMove('h2e2')
      .rename('版本测试棋谱');
  return tree.record.copyWith(
    id: 'local-$remoteRecordId',
    createdAt: now,
    updatedAt: now,
    source: 'subscription',
    remoteRecordId: remoteRecordId,
    remoteCategoryId: 'cat-versioned',
    remoteVersion: version,
    remoteChecksum: 'sha256:$remoteRecordId-v$version',
    downloadedAt: now,
  );
}

class _VersionedDownloadRepository implements OnlineRecordRepository {
  _VersionedDownloadRepository({required this.version});

  final int version;
  var downloadCount = 0;
  final _updatedAt = DateTime.parse('2026-06-13T12:00:00+08:00');

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    return [
      OnlineRecordCategory(
        id: 'cat-versioned',
        title: '版本测试分类',
        sortOrder: 10,
        recordCount: 1,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        updatedAt: _updatedAt,
      ),
    ];
  }

  @override
  Future<List<OnlineRecordSummary>> loadRecords(String categoryId) async {
    return [
      OnlineRecordSummary(
        id: 'rec-versioned-001',
        categoryId: categoryId,
        title: '版本测试棋谱',
        fileName: '版本测试棋谱.pfc',
        version: version,
        checksum: 'sha256:rec-versioned-001-v$version',
        sizeBytes: 2048,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        updatedAt: _updatedAt,
      ),
    ];
  }

  @override
  Future<GameRecord> downloadRecord(String recordId) async {
    downloadCount += 1;
    return _subscriptionRecord(remoteRecordId: recordId, version: version);
  }
}
```

### 步骤 3：运行集成测试，确认当前失败

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/game_record_app_integration_test.dart
```

预期：失败，因为主界面还没有传入 `savedRecords`，也没有处理 `OnlineRecordDownloadRequest`。

### 步骤 4：修改 `_openOnlineSubscriptions`

在 `D:\js\pikafish_app\apps\mobile\lib\app\pikafish_app.dart` 中，将 `_openOnlineSubscriptions` 改成：

```dart
Future<void> _openOnlineSubscriptions() async {
  final request = await showOnlineRecordSubscriptionDialog(
    context: context,
    repository: _onlineRecordRepository,
    savedRecords: _gameRecordController.state.savedRecords,
  );
  if (!mounted || request == null) {
    return;
  }

  try {
    final record = await _onlineRecordRepository.downloadRecord(
      request.record.id,
    );
    await _gameRecordController.saveDownloadedSubscription(record);
    if (!mounted) {
      return;
    }
    _showSnackBar(request.isUpdate ? '棋谱已更新' : '棋谱已保存');
  } on OnlineRecordHttpException catch (error) {
    _showSnackBar(_onlineRecordErrorMessage(error.code));
  } on FormatException {
    _showSnackBar('棋谱格式错误');
  } on StateError {
    _showSnackBar('棋谱下载失败');
  } catch (_) {
    _showSnackBar('棋谱下载失败');
  }
}
```

### 步骤 5：运行集成测试

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/game_record_app_integration_test.dart
```

预期：通过。

### 步骤 6：提交任务 4

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/app/pikafish_app.dart apps/mobile/test/game_record/game_record_app_integration_test.dart
git commit -m "主界面接入订阅棋谱版本更新"
```

---

## 任务 5：更新清单并做集中验证

**文件：**

- 修改：`D:\js\pikafish_app\plan.md`

### 步骤 1：更新 `plan.md`

将线上订阅相关条目整理为：

```markdown
- ✅ 线上订阅分类列表真实接口接入
- ✅ 线上订阅棋谱列表真实接口接入
- ✅ 线上订阅棋谱下载保存到“已保存”
- ✅ 已下载棋谱状态提示
- ✅ 同版本棋谱禁止重复下载
- ✅ 线上版本更高时允许更新
- ✅ 更新前弹窗提醒覆盖本地修改
- ✅ 分类/棋谱列表加载失败重试
```

保留或新增以下未完成项：

```markdown
- ❌ 服务端 cbf 上传并转换成 pfc
- ❌ 订阅棋谱权限和购买状态接入
- ❌ 订阅分类版本同步
- ❌ 已下载棋谱的本地修改冲突检测
- ❌ 同版本 checksum 异常提示
- ❌ 订阅棋谱批量下载
- ❌ 订阅棋谱删除本地副本
```

### 步骤 2：运行重点测试

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart test/game_record/online_record_subscription_dialog_test.dart test/game_record/game_record_app_integration_test.dart
```

预期：全部通过。

### 步骤 3：运行静态检查

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter analyze
```

预期：没有分析错误。如果存在历史遗留警告，需要在最终说明中记录。

### 步骤 4：构建调试包

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter build apk --debug
```

预期：生成 `build\app\outputs\flutter-apk\app-debug.apk`。

### 步骤 5：提交任务 5

```powershell
cd D:\js\pikafish_app
git add -- plan.md
git commit -m "更新线上棋谱版本机制清单"
```

---

## 最终验证

所有任务完成后运行：

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart test/game_record/online_record_subscription_dialog_test.dart test/game_record/game_record_app_integration_test.dart
flutter analyze
flutter build apk --debug
```

预期：

- 三组重点测试全部通过。
- `flutter analyze` 没有错误。
- 调试 APK 构建成功。

## 模拟器手动验收

1. 启动 App。
2. 打开设置菜单。
3. 点击“线上订阅”。
4. 进入一个分类。
5. 下载一个未下载棋谱。
6. 再次打开“线上订阅”。
7. 确认同一棋谱显示“已下载”，并且不能重复下载。
8. 将服务端示例 catalog 中该棋谱版本号改高。
9. 再次打开“线上订阅”。
10. 确认同一棋谱显示“更新”。
11. 点击“更新”。
12. 确认弹出覆盖提醒。
13. 点击“取消”，确认没有下载。
14. 再次点击“更新”，确认后检查“已保存”里只有一条记录，并且版本已更新。
