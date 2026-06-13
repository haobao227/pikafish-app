# Online Record Download Version Experience Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add App-side online record download state, duplicate prevention, update-only-when-version-is-newer behavior, update overwrite confirmation, and retry UI for subscription loading failures.

**Architecture:** Add a small domain helper that compares `OnlineRecordSummary` with local saved `GameRecord` subscription metadata. Keep the subscription dialog responsible for list loading, state display, update confirmation, and returning a download/update request; keep `_AnalysisHome` responsible for calling the repository and saving the downloaded `.pfc`.

**Tech Stack:** Flutter, Dart 3.12, `flutter_test`, existing `OnlineRecordRepository`, `GameRecordController`, and `.pfc` record metadata.

---

## File Structure

- Create `apps/mobile/lib/features/game_record/domain/online_record_download_state.dart`
  - Defines `OnlineRecordDownloadAction`, `OnlineRecordDownloadStateKind`, `OnlineRecordDownloadState`, `OnlineRecordDownloadRequest`.
  - Exposes `resolveOnlineRecordDownloadState` for pure status calculation.
- Create `apps/mobile/test/game_record/online_record_download_state_test.dart`
  - Covers locked, not downloaded, downloaded, and update-available rules.
- Modify `apps/mobile/lib/features/game_record/presentation/online_record_subscription_dialog.dart`
  - Return `OnlineRecordDownloadRequest?` instead of `OnlineRecordSummary?`.
  - Accept local `savedRecords`.
  - Render state labels and disable duplicate downloads.
  - Confirm before update.
  - Render load failures and retry buttons.
- Modify `apps/mobile/test/game_record/online_record_subscription_dialog_test.dart`
  - Update existing expectations for the new return type.
  - Add downloaded/update/confirm/cancel/retry coverage.
- Modify `apps/mobile/lib/app/pikafish_app.dart`
  - Pass `savedRecords` into the dialog.
  - Download by `request.record.id`.
  - Show different success messages for download and update.
- Modify `apps/mobile/test/game_record/game_record_app_integration_test.dart`
  - Cover same-version duplicate prevention and higher-version overwrite.
- Modify `plan.md`
  - Mark this phase as completed and keep remaining expansion items visible.

---

### Task 1: Add Pure Download State Model

**Files:**
- Create: `D:\js\pikafish_app\apps\mobile\lib\features\game_record\domain\online_record_download_state.dart`
- Create: `D:\js\pikafish_app\apps\mobile\test\game_record\online_record_download_state_test.dart`

- [ ] **Step 1: Write the failing state tests**

Create `D:\js\pikafish_app\apps\mobile\test\game_record\online_record_download_state_test.dart`:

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
      savedRecords: [_saved(remoteRecordId: 'remote-1', remoteVersion: 2, now: now)],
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
      savedRecords: [_saved(remoteRecordId: 'remote-1', remoteVersion: 2, now: now)],
    );

    expect(state.kind, OnlineRecordDownloadStateKind.downloaded);
    expect(state.localVersion, 2);
    expect(state.action, isNull);
    expect(state.canSubmit, isFalse);
  });

  test('higher online version is updateable', () {
    final state = resolveOnlineRecordDownloadState(
      record: _summary(id: 'remote-1', version: 3),
      savedRecords: [_saved(remoteRecordId: 'remote-1', remoteVersion: 2, now: now)],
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

- [ ] **Step 2: Run the new test to verify it fails**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart
```

Expected: FAIL because `online_record_download_state.dart` does not exist.

- [ ] **Step 3: Implement the state model**

Create `D:\js\pikafish_app\apps\mobile\lib\features\game_record\domain\online_record_download_state.dart`:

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

- [ ] **Step 4: Run the state tests**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart
```

Expected: PASS.

- [ ] **Step 5: Commit Task 1**

Run:

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/features/game_record/domain/online_record_download_state.dart apps/mobile/test/game_record/online_record_download_state_test.dart
git commit -m "Add online record download state model"
```

---

### Task 2: Add Dialog Download State, Update Return Type, and Update Confirmation

**Files:**
- Modify: `D:\js\pikafish_app\apps\mobile\lib\features\game_record\presentation\online_record_subscription_dialog.dart`
- Modify: `D:\js\pikafish_app\apps\mobile\test\game_record\online_record_subscription_dialog_test.dart`

- [ ] **Step 1: Update dialog tests for request return type**

In `D:\js\pikafish_app\apps\mobile\test\game_record\online_record_subscription_dialog_test.dart`, change the host helper to return `OnlineRecordDownloadRequest` and accept saved records:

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

Add imports at the top:

```dart
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record_download_state.dart';
```

Update the final existing test:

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

- [ ] **Step 2: Add dialog status and update confirmation tests**

Append these tests to `online_record_subscription_dialog_test.dart`:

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

Add these helpers at the bottom of the test file:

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

- [ ] **Step 3: Run dialog tests to verify failures**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

Expected: FAIL because the dialog still returns `OnlineRecordSummary?`, does not accept `savedRecords`, and does not show update confirmation.

- [ ] **Step 4: Update dialog signature and state**

Modify the top of `online_record_subscription_dialog.dart`:

```dart
import '../domain/game_record.dart';
import '../domain/online_record_download_state.dart';
```

Change the exported function and widget constructor:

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

Add this helper inside `_OnlineRecordSubscriptionDialogState`:

```dart
OnlineRecordDownloadState _downloadStateFor(OnlineRecordSummary record) {
  return resolveOnlineRecordDownloadState(
    record: record,
    savedRecords: widget.savedRecords,
  );
}
```

- [ ] **Step 5: Render status labels in record rows**

Inside the record `ListTile` builder, replace the existing subtitle/trailing block with:

```dart
final downloadState = _downloadStateFor(record);
return ListTile(
  selected: selected,
  selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
  leading: Icon(
    Icons.insert_drive_file_outlined,
    color: record.locked ? null : Colors.lightGreen,
  ),
  title: Text(record.title),
  subtitle: Text(
    'v${record.version} · ${_formatSize(record.sizeBytes)} · ${downloadState.description}',
  ),
  trailing: record.locked ? const Icon(Icons.lock_outline) : null,
  onTap: record.locked
      ? null
      : () {
          setState(() {
            _selectedRecord = record;
            _message = null;
          });
        },
);
```

- [ ] **Step 6: Make the main action label dynamic**

Add:

```dart
String get _primaryActionLabel {
  final record = _selectedRecord;
  if (record == null) {
    return '下载';
  }
  return _downloadStateFor(record).primaryLabel;
}
```

Change the actions for the record page:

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

- [ ] **Step 7: Implement duplicate prevention and update confirmation**

Replace `_downloadSelected`:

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

- [ ] **Step 8: Run dialog tests**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

Expected: PASS.

- [ ] **Step 9: Commit Task 2**

Run:

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/features/game_record/presentation/online_record_subscription_dialog.dart apps/mobile/test/game_record/online_record_subscription_dialog_test.dart
git commit -m "Add online record download state to dialog"
```

---

### Task 3: Add Dialog Loading Failure and Retry UI

**Files:**
- Modify: `D:\js\pikafish_app\apps\mobile\lib\features\game_record\presentation\online_record_subscription_dialog.dart`
- Modify: `D:\js\pikafish_app\apps\mobile\test\game_record\online_record_subscription_dialog_test.dart`

- [ ] **Step 1: Add retry tests for category and record loading**

Append to `online_record_subscription_dialog_test.dart`:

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

Add this helper repository:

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

- [ ] **Step 2: Run dialog tests to verify failure**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

Expected: FAIL because loading errors escape instead of rendering retry UI.

- [ ] **Step 3: Add load error state to the dialog**

Add fields:

```dart
String? _loadError;
```

Update `_buildBody` before rendering category or record lists:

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

Add a private widget to the bottom of the file:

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

- [ ] **Step 4: Catch load exceptions**

Replace `_loadCategories` with:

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

In `_openCategory`, add `_loadError = null` to the initial `setState`, then wrap `loadRecords`:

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

In `_backToCategories`, clear `_loadError`.

- [ ] **Step 5: Run dialog tests**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

Expected: PASS.

- [ ] **Step 6: Commit Task 3**

Run:

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/features/game_record/presentation/online_record_subscription_dialog.dart apps/mobile/test/game_record/online_record_subscription_dialog_test.dart
git commit -m "Add retry UI for online record dialog"
```

---

### Task 4: Integrate Download Requests in the Main App

**Files:**
- Modify: `D:\js\pikafish_app\apps\mobile\lib\app\pikafish_app.dart`
- Modify: `D:\js\pikafish_app\apps\mobile\test\game_record\game_record_app_integration_test.dart`

- [ ] **Step 1: Add integration test for duplicate prevention**

Append to `game_record_app_integration_test.dart`:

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

- [ ] **Step 2: Add integration test for higher-version update**

Append:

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
  expect(memoryController.state.savedRecords.single.remoteRecordId, 'rec-versioned-001');
  expect(memoryController.state.savedRecords.single.remoteVersion, 2);
  expect(find.text('棋谱已更新'), findsOneWidget);
});
```

Add helper record/repository:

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

Add this import near the existing game record imports if not already present:

```dart
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
```

- [ ] **Step 3: Run integration tests to verify failures**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/game_record_app_integration_test.dart
```

Expected: FAIL because `_openOnlineSubscriptions` does not pass local saved records and still expects `OnlineRecordSummary`.

- [ ] **Step 4: Update `_openOnlineSubscriptions`**

In `D:\js\pikafish_app\apps\mobile\lib\app\pikafish_app.dart`, replace `_openOnlineSubscriptions` with:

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

- [ ] **Step 5: Run integration tests**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/game_record_app_integration_test.dart
```

Expected: PASS.

- [ ] **Step 6: Commit Task 4**

Run:

```powershell
cd D:\js\pikafish_app
git add -- apps/mobile/lib/app/pikafish_app.dart apps/mobile/test/game_record/game_record_app_integration_test.dart
git commit -m "Integrate online record versioned downloads"
```

---

### Task 5: Update Tracking Docs and Run Focused Verification

**Files:**
- Modify: `D:\js\pikafish_app\plan.md`

- [ ] **Step 1: Update `plan.md`**

Open `D:\js\pikafish_app\plan.md` and update the online subscription section so these items are marked complete:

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

Keep these items as incomplete if they already exist, or add them under the remaining tasks:

```markdown
- ❌ 服务端 cbf 上传并转换成 pfc
- ❌ 订阅棋谱权限和购买状态接入
- ❌ 订阅分类版本同步
- ❌ 已下载棋谱的本地修改冲突检测
- ❌ 同版本 checksum 异常提示
- ❌ 订阅棋谱批量下载
- ❌ 订阅棋谱删除本地副本
```

- [ ] **Step 2: Run focused tests**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart test/game_record/online_record_subscription_dialog_test.dart test/game_record/game_record_app_integration_test.dart
```

Expected: PASS for all three test files.

- [ ] **Step 3: Run analyzer**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter analyze
```

Expected: No analyzer errors. Existing warnings should be recorded in the final status if they appear.

- [ ] **Step 4: Run a debug build**

Run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter build apk --debug
```

Expected: `build\app\outputs\flutter-apk\app-debug.apk` is produced.

- [ ] **Step 5: Commit Task 5**

Run:

```powershell
cd D:\js\pikafish_app
git add -- plan.md
git commit -m "Update online record version plan status"
```

---

## Final Verification

After all tasks are complete, run:

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter test test/game_record/online_record_download_state_test.dart test/game_record/online_record_subscription_dialog_test.dart test/game_record/game_record_app_integration_test.dart
flutter analyze
flutter build apk --debug
```

Expected:

- All focused tests pass.
- Analyzer has no errors.
- Debug APK builds successfully.

Manual emulator smoke test:

1. Start the app.
2. Open settings menu.
3. Tap `线上订阅`.
4. Enter a category.
5. Download an undownloaded chess record.
6. Reopen `线上订阅`.
7. Verify the same record shows `已下载` and cannot download again.
8. Change the server catalog sample version to a higher version.
9. Reopen `线上订阅`.
10. Verify the same record shows `更新`.
11. Tap `更新`.
12. Verify the overwrite reminder appears.
13. Tap `取消` and verify no download occurs.
14. Tap `更新` again, confirm, and verify the saved record is updated without duplicate saved entries.
