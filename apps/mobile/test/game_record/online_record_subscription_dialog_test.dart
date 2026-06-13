import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/data/online_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record_download_state.dart';
import 'package:pikafish_mobile/features/game_record/presentation/online_record_subscription_dialog.dart';

void main() {
  testWidgets('shows online categories with cancel only', (tester) async {
    await _pumpHost(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('\u8f7d\u5165\u5bf9\u5c40'), findsOneWidget);
    expect(find.text('\u8def\u5f84: /'), findsOneWidget);
    expect(
      find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
      findsOneWidget,
    );
    expect(find.text('\u53d6\u6d88'), findsOneWidget);
    expect(find.text('\u4e0b\u8f7d'), findsNothing);
  });

  testWidgets('opens records inside a category', (tester) async {
    await _pumpHost(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        '\u8def\u5f84: /\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7',
      ),
      findsOneWidget,
    );
    expect(find.text('..'), findsOneWidget);
    expect(find.text('\u4e94\u516d\u70ae\u70ae8\u8fdb4\u53d8'), findsOneWidget);
    expect(find.text('\u4e0b\u8f7d'), findsOneWidget);
    expect(find.text('\u4fe1\u606f'), findsOneWidget);
    expect(find.text('\u53d6\u6d88'), findsOneWidget);
  });

  testWidgets('download requires a selected record', (tester) async {
    await _pumpHost(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u4e0b\u8f7d'));
    await tester.pump();

    expect(find.text('\u8bf7\u9009\u62e9\u68cb\u8c31'), findsOneWidget);
  });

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

  testWidgets('already downloaded record cannot be downloaded again', (
    tester,
  ) async {
    OnlineRecordDownloadRequest? selected;
    await _pumpHost(
      tester,
      savedRecords: [_savedSubscription('rec-wuliupao-001', 1)],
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

    expect(find.textContaining('已下载 v1'), findsOneWidget);
    expect(find.text('\u5df2\u4e0b\u8f7d'), findsOneWidget);

    await tester.tap(find.text('\u5df2\u4e0b\u8f7d'));
    await tester.pump();

    expect(find.text('\u68cb\u8c31\u5df2\u4e0b\u8f7d'), findsOneWidget);
    expect(selected, isNull);
  });

  testWidgets('update can be canceled before returning a request', (
    tester,
  ) async {
    OnlineRecordDownloadRequest? selected;
    await _pumpHost(
      tester,
      repository: _VersionedOnlineRecordRepository(version: 2),
      savedRecords: [_savedSubscription('rec-wuliupao-001', 1)],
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

    await tester.tap(find.text('取消').last);
    await tester.pumpAndSettle();

    expect(selected, isNull);
    expect(find.text('测试棋谱'), findsOneWidget);
  });

  testWidgets('update confirmation returns update request', (tester) async {
    OnlineRecordDownloadRequest? selected;
    await _pumpHost(
      tester,
      repository: _VersionedOnlineRecordRepository(version: 2),
      savedRecords: [_savedSubscription('rec-wuliupao-001', 1)],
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
}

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

GameRecord _savedSubscription(String remoteRecordId, int remoteVersion) {
  return GameRecord(
    id: 'local-$remoteRecordId',
    title: '本地订阅棋谱',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
    initialFen: 'startpos',
    rootNodeId: 'root',
    currentNodeId: 'root',
    nodes: const {},
    source: 'subscription',
    remoteRecordId: remoteRecordId,
    remoteVersion: remoteVersion,
  );
}

class _VersionedOnlineRecordRepository implements OnlineRecordRepository {
  _VersionedOnlineRecordRepository({required this.version});

  final int version;

  static final _updatedAt = DateTime.parse('2026-06-13T12:00:00+08:00');

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    return [
      OnlineRecordCategory(
        id: 'cat-test',
        title: '测试分类',
        sortOrder: 1,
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
        fileName: 'test.pfc',
        version: version,
        checksum: 'sha256:test-v$version',
        sizeBytes: 58320,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        updatedAt: _updatedAt,
      ),
    ];
  }

  @override
  Future<GameRecord> downloadRecord(String recordId) {
    throw UnimplementedError();
  }
}
