import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';
import 'package:pikafish_mobile/features/board/domain/board_theme.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';
import 'package:pikafish_mobile/features/game_record/application/game_record_controller.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/data/http_online_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/data/online_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/record_collection.dart';
import 'package:pikafish_mobile/features/game_record/export/game_animation_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late GameRecordController controller;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pfc_app_');
    controller = GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse(pikafishStartingFen),
    );
    await controller.load();
  });

  tearDown(() async {
    controller.dispose();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('menu exposes game record actions', (tester) async {
    await tester.pumpWidget(PikafishApp(gameRecordController: controller));

    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();

    expect(find.text('局面 & 棋谱'), findsOneWidget);

    await tester.tap(find.text('局面 & 棋谱'));
    await tester.pumpAndSettle();

    expect(find.text('复制局面'), findsOneWidget);
    expect(find.text('复制棋谱'), findsOneWidget);
    expect(find.text('粘贴 局面/棋谱'), findsOneWidget);
    expect(find.text('打开棋谱'), findsOneWidget);
    expect(find.text('保存棋谱'), findsOneWidget);
  });

  testWidgets('export animated gif action saves current game line', (
    tester,
  ) async {
    final exporter = _FakeGameAnimationExporter();

    await tester.pumpWidget(
      PikafishApp(
        gameRecordController: controller,
        gameAnimationExporter: exporter,
      ),
    );
    await _openGameRecordSubmenu(tester);
    expect(find.text('\u5bfc\u51fa\u52a8\u56fe'), findsOneWidget);

    await tester.tap(find.text('\u5bfc\u51fa\u52a8\u56fe'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(exporter.calls, 1);
    expect(exporter.record, controller.state.tree.record);
    expect(exporter.currentNodeId, controller.state.tree.currentNode.id);
    expect(exporter.boardThemeId, 'wood2');
    expect(
      find.text('\u5f53\u524d\u5c40\u9762\u5df2\u4fdd\u5b58\u5230\u76f8\u518c'),
      findsOneWidget,
    );
  });

  testWidgets('copy position writes full FEN to the system clipboard', (
    tester,
  ) async {
    String? clipboardText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        });

    await tester.pumpWidget(PikafishApp(gameRecordController: controller));
    await _openGameRecordSubmenu(tester);
    await tester.tap(find.text('复制局面'));
    await tester.pump();

    expect(clipboardText, '$pikafishStartingFen - - 0 1');
  });

  testWidgets('save game stores current record in saved records', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(540, 1200));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(gameRecordController: controller));
    await _playOpeningMove(tester);
    expect(controller.state.tree.isEmpty, isFalse);
    await _openGameRecordSubmenu(tester);
    expect(find.text('保存棋谱'), findsOneWidget);
    final saveButtonFinder = find.widgetWithText(MenuItemButton, '保存棋谱');
    expect(saveButtonFinder, findsOneWidget);
    final saveButton = tester.widget<MenuItemButton>(saveButtonFinder);
    expect(saveButton.onPressed, isNotNull);
    await _runActionAndWait(
      tester,
      saveButton.onPressed!,
      () => controller.state.savedRecords.isNotEmpty,
    );

    expect(controller.state.savedRecords, hasLength(1));
  });

  testWidgets('reset after one move saves the previous game to history', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(540, 1200));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(gameRecordController: controller));
    await _playOpeningMove(tester);
    expect(controller.state.tree.isEmpty, isFalse);
    final resetButtonFinder = find.byKey(
      const ValueKey('toolbar_new_position'),
    );
    final resetButton = tester.widget<InkWell>(resetButtonFinder);
    expect(resetButton.onTap, isNotNull);
    await _runActionAndWait(
      tester,
      resetButton.onTap!,
      () => controller.state.historyRecords.isNotEmpty,
    );

    expect(controller.state.historyRecords, hasLength(1));
  });

  testWidgets('record branch preview draws an arrow on the board', (
    tester,
  ) async {
    controller.recordMove('h2e2');
    controller.recordMove('h9g7');
    controller.goPrevious();
    controller.recordMove('b9c7');
    controller.goPrevious();

    await tester.pumpWidget(PikafishApp(gameRecordController: controller));
    final arrows = _paintedBoardArrows(tester);

    expect(arrows, hasLength(1));
    expect(arrows.single.from, const BoardSquare(7, 0));
    expect(arrows.single.to, const BoardSquare(6, 2));
  });

  testWidgets('record playback advances every two seconds and stops at end', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(540, 1200));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });
    controller.recordMove('h2e2');
    controller.recordMove('h9g7');
    controller.goPrevious();
    controller.goPrevious();

    await tester.pumpWidget(PikafishApp(gameRecordController: controller));
    await tester.tap(find.text('\u5bfc\u822a'));
    await tester.pump();
    await tester.tap(find.text('\u64ad\u653e'));
    await tester.pump();

    expect(find.text('\u6682\u505c'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(controller.state.currentNode.ply, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(controller.state.currentNode.ply, 2);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('\u64ad\u653e'), findsOneWidget);
  });

  testWidgets(
    'online subscription downloads selected record into saved records',
    (tester) async {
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
      final initialRecordId = memoryController.state.tree.record.id;

      await tester.pumpWidget(
        PikafishApp(
          gameRecordController: memoryController,
          onlineRecordRepository: MockOnlineRecordRepository(),
        ),
      );
      await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
      await tester.pumpAndSettle();
      expect(find.text('\u7ebf\u4e0a\u8ba2\u9605'), findsOneWidget);

      await tester.tap(find.text('\u7ebf\u4e0a\u8ba2\u9605'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u4e94\u516d\u70ae\u70ae8\u8fdb4\u53d8'));
      await tester.pump();
      await tester.tap(find.text('\u4e0b\u8f7d'));
      await tester.pumpAndSettle();
      await _waitForCondition(
        tester,
        () => memoryController.state.savedRecords.isNotEmpty,
      );

      expect(memoryController.state.tree.record.id, initialRecordId);
      expect(memoryController.state.savedRecords, hasLength(1));
      expect(
        memoryController.state.savedRecords.single.remoteRecordId,
        'rec-wuliupao-001',
      );
      expect(memoryController.state.savedRecords.single.source, 'subscription');
    },
  );

  testWidgets(
    'online subscription does not download already saved same version record',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(540, 1200));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });
      final repository = _MemoryGameRecordRepository();
      await repository.saveDownloadedSubscription(
        _subscriptionRecord(remoteRecordId: 'rec-versioned-001', version: 1),
      );
      final memoryController = GameRecordController(
        repository: repository,
        initialPosition: FenCodec.parse(pikafishStartingFen),
      );
      await memoryController.load();
      addTearDown(memoryController.dispose);
      final onlineRepository = _VersionedDownloadRepository(version: 1);

      await tester.pumpWidget(
        PikafishApp(
          gameRecordController: memoryController,
          onlineRecordRepository: onlineRepository,
        ),
      );
      await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7ebf\u4e0a\u8ba2\u9605'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7248\u672c\u6d4b\u8bd5\u5206\u7c7b'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7248\u672c\u6d4b\u8bd5\u68cb\u8c31'));
      await tester.pump();

      expect(find.text('\u5df2\u4e0b\u8f7d'), findsOneWidget);

      await tester.tap(find.text('\u5df2\u4e0b\u8f7d'));
      await tester.pump();

      expect(onlineRepository.downloadCount, 0);
      expect(memoryController.state.savedRecords, hasLength(1));
      expect(memoryController.state.savedRecords.single.remoteVersion, 1);
      expect(find.text('\u68cb\u8c31\u5df2\u4e0b\u8f7d'), findsOneWidget);
    },
  );

  testWidgets(
    'online subscription updates saved record when remote version is newer',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(540, 1200));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });
      final repository = _MemoryGameRecordRepository();
      await repository.saveDownloadedSubscription(
        _subscriptionRecord(remoteRecordId: 'rec-versioned-001', version: 1),
      );
      final memoryController = GameRecordController(
        repository: repository,
        initialPosition: FenCodec.parse(pikafishStartingFen),
      );
      await memoryController.load();
      addTearDown(memoryController.dispose);
      final onlineRepository = _VersionedDownloadRepository(version: 2);

      await tester.pumpWidget(
        PikafishApp(
          gameRecordController: memoryController,
          onlineRecordRepository: onlineRepository,
        ),
      );
      await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7ebf\u4e0a\u8ba2\u9605'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7248\u672c\u6d4b\u8bd5\u5206\u7c7b'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7248\u672c\u6d4b\u8bd5\u68cb\u8c31'));
      await tester.pump();

      expect(find.text('\u66f4\u65b0'), findsOneWidget);

      await tester.tap(find.text('\u66f4\u65b0'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('online_record_update_confirm')));
      await tester.pumpAndSettle();
      await _waitForCondition(
        tester,
        () =>
            onlineRepository.downloadCount == 1 &&
            memoryController.state.savedRecords.single.remoteVersion == 2,
      );

      expect(onlineRepository.downloadCount, 1);
      expect(onlineRepository.downloadedRecordIds, ['rec-versioned-001']);
      expect(memoryController.state.savedRecords, hasLength(1));
      expect(memoryController.state.savedRecords.single.remoteVersion, 2);
      expect(find.text('\u68cb\u8c31\u5df2\u66f4\u65b0'), findsOneWidget);
    },
  );

  testWidgets('online subscription uses configured HTTP endpoint by default', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(540, 1200));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });
    final httpClientFactory = _FakeOnlineRecordHttpClientFactory(
      accessKey: 'secret',
    );
    final memoryController = GameRecordController(
      repository: _MemoryGameRecordRepository(),
      initialPosition: FenCodec.parse(pikafishStartingFen),
    );
    await memoryController.load();
    addTearDown(memoryController.dispose);

    await httpClientFactory.run(() async {
      await tester.pumpWidget(
        PikafishApp(
          gameRecordController: memoryController,
          serverUrl: 'ws://records.example.test/ws',
          accessKey: 'secret',
        ),
      );
      await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7ebf\u4e0a\u8ba2\u9605'));
      await tester.pumpAndSettle();

      expect(find.text('\u771f\u5b9e\u63a5\u53e3\u5206\u7c7b'), findsOneWidget);

      await tester.tap(find.text('\u771f\u5b9e\u63a5\u53e3\u5206\u7c7b'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u771f\u5b9e\u63a5\u53e3\u68cb\u8c31'));
      await tester.pump();
      await tester.tap(find.text('\u4e0b\u8f7d'));
      await tester.pumpAndSettle();
      await _waitForCondition(
        tester,
        () => memoryController.state.savedRecords.isNotEmpty,
      );
    });

    expect(httpClientFactory.requestedPaths, [
      '/api/records/categories',
      '/api/records/categories/cat-real/records',
      '/api/records/records/rec-real-001/download',
    ]);
    expect(memoryController.state.savedRecords, hasLength(1));
    expect(
      memoryController.state.savedRecords.single.remoteRecordId,
      'rec-real-001',
    );
    expect(memoryController.state.savedRecords.single.source, 'subscription');
  });

  testWidgets('online subscription maps HTTP download errors to messages', (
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

    await tester.pumpWidget(
      PikafishApp(
        gameRecordController: memoryController,
        onlineRecordRepository: _ThrowingOnlineRecordRepository(),
      ),
    );
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7ebf\u4e0a\u8ba2\u9605'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u9519\u8bef\u5206\u7c7b'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u65e0\u6743\u68cb\u8c31'));
    await tester.pump();
    await tester.tap(find.text('\u4e0b\u8f7d'));
    await tester.pumpAndSettle();

    expect(
      find.text('\u68cb\u8c31\u65e0\u4e0b\u8f7d\u6743\u9650'),
      findsOneWidget,
    );
  });
}

Future<void> _openGameRecordSubmenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('设置'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('局面 & 棋谱'));
  await tester.pumpAndSettle();
}

Future<void> _playOpeningMove(WidgetTester tester) async {
  await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
  await tester.pump();
  await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
  await tester.pump();
}

Offset _boardPoint(WidgetTester tester, BoardSquare square) {
  final boardFinder = find.byType(BoardView);
  final boardView = tester.widget<BoardView>(boardFinder);
  final size = tester.getSize(boardFinder);
  final theme = boardThemeById(boardView.boardThemeId);
  final layout = XiangqiBoardLayout.fromSize(size, themeLayout: theme.layout);
  final renderBox = tester.renderObject<RenderBox>(boardFinder);
  return renderBox.localToGlobal(layout.intersection(square.file, square.rank));
}

Future<void> _runActionAndWait(
  WidgetTester tester,
  VoidCallback action,
  bool Function() condition, {
  int maxAttempts = 20,
}) async {
  var reached = false;
  await tester.runAsync(() async {
    action();
    for (var index = 0; index < maxAttempts; index += 1) {
      if (condition()) {
        reached = true;
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  });
  await tester.pump();
  if (!reached && !condition()) {
    fail('Condition was not reached after $maxAttempts attempts');
  }
}

Future<void> _waitForCondition(
  WidgetTester tester,
  bool Function() condition, {
  int maxAttempts = 20,
}) async {
  var reached = false;
  await tester.runAsync(() async {
    for (var index = 0; index < maxAttempts; index += 1) {
      if (condition()) {
        reached = true;
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  });
  await tester.pump();
  if (!reached && !condition()) {
    fail('Condition was not reached after $maxAttempts attempts');
  }
}

List<BoardArrow> _paintedBoardArrows(WidgetTester tester) {
  final painters = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<BoardPainter>();
  for (final painter in painters) {
    if (!painter.drawBoard && painter.arrows.isNotEmpty) {
      return painter.arrows;
    }
  }
  return const [];
}

class _FakeGameAnimationExporter implements GameAnimationExporter {
  var calls = 0;
  GameRecord? record;
  String? currentNodeId;
  String? boardThemeId;
  bool? flipped;

  @override
  Future<GameAnimationExportResult> export({
    required GameRecord record,
    required String currentNodeId,
    required String boardThemeId,
    required bool flipped,
  }) async {
    calls += 1;
    this.record = record;
    this.currentNodeId = currentNodeId;
    this.boardThemeId = boardThemeId;
    this.flipped = flipped;
    return const GameAnimationExportResult(
      filePath: 'test.gif',
      galleryUri: 'content://pikafish/test.gif',
      frameCount: 1,
    );
  }
}

class _MemoryGameRecordRepository extends GameRecordRepository {
  _MemoryGameRecordRepository() : super(Directory.systemTemp);

  final List<GameRecord> _saved = [];
  final List<GameRecord> _history = [];

  @override
  Future<List<GameRecord>> loadSaved() async {
    return List<GameRecord>.unmodifiable(_saved);
  }

  @override
  Future<List<GameRecord>> loadHistory() async {
    return List<GameRecord>.unmodifiable(_history);
  }

  @override
  Future<void> saveSaved(GameRecord record) async {
    _saved.add(record);
  }

  @override
  Future<void> saveHistory(GameRecord record) async {
    _history.add(record);
  }

  @override
  Future<void> saveDownloadedSubscription(GameRecord record) async {
    final index = _saved.indexWhere(
      (saved) => saved.remoteRecordId == record.remoteRecordId,
    );
    if (index == -1) {
      _saved.add(record);
      return;
    }
    _saved[index] = record.copyWith(
      id: _saved[index].id,
      createdAt: _saved[index].createdAt,
    );
  }

  @override
  Future<void> rename({
    required RecordCollection collection,
    required String id,
    required String title,
  }) async {}

  @override
  Future<void> delete({
    required RecordCollection collection,
    required String id,
  }) async {}
}

class _FakeOnlineRecordHttpClientFactory {
  _FakeOnlineRecordHttpClientFactory({required this.accessKey});

  final String accessKey;
  final requestedPaths = <String>[];

  Future<T> run<T>(Future<T> Function() body) {
    return HttpOverrides.runZoned(
      body,
      createHttpClient: (_) => _FakeOnlineRecordHttpClient(this),
    );
  }

  _FakeHttpClientResponse responseFor(Uri uri, String? requestAccessKey) {
    requestedPaths.add(uri.path);
    if (requestAccessKey != accessKey) {
      return _FakeHttpClientResponse(401, {
        'ok': false,
        'code': 'unauthorized',
        'message': 'Unauthorized',
      });
    }

    switch (uri.path) {
      case '/api/records/categories':
        return _FakeHttpClientResponse(200, {
          'ok': true,
          'categories': [
            {
              'id': 'cat-real',
              'title': '\u771f\u5b9e\u63a5\u53e3\u5206\u7c7b',
              'sortOrder': 10,
              'recordCount': 1,
              'accessTier': 'free',
              'entitlementKey': null,
              'locked': false,
              'updatedAt': '2026-06-13T12:00:00.000+08:00',
            },
          ],
        });
      case '/api/records/categories/cat-real/records':
        return _FakeHttpClientResponse(200, {
          'ok': true,
          'categoryId': 'cat-real',
          'records': [
            {
              'id': 'rec-real-001',
              'categoryId': 'cat-real',
              'title': '\u771f\u5b9e\u63a5\u53e3\u68cb\u8c31',
              'fileName': '\u771f\u5b9e\u63a5\u53e3\u68cb\u8c31.pfc',
              'version': 1,
              'checksum': 'sha256:rec-real-001-v1',
              'sizeBytes': 1684,
              'accessTier': 'free',
              'entitlementKey': null,
              'locked': false,
              'updatedAt': '2026-06-13T12:00:00.000+08:00',
            },
          ],
        });
      case '/api/records/records/rec-real-001/download':
        return _FakeHttpClientResponse(200, {
          'format': 'pikafish.pfc',
          'pfcVersion': 1,
          'type': 'xiangqi_game',
          'id': 'remote-rec-real-001',
          'title': '\u771f\u5b9e\u63a5\u53e3\u68cb\u8c31',
          'createdAt': '2026-06-13T12:00:00.000+08:00',
          'updatedAt': '2026-06-13T12:00:00.000+08:00',
          'initialFen':
              'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
          'rootNodeId': 'root',
          'currentNodeId': 'root',
          'nodes': [
            {
              'id': 'root',
              'parentId': null,
              'ply': 0,
              'beforeFen': null,
              'afterFen':
                  'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
              'moveUci': null,
              'moveText': '\u5f00\u59cb',
              'comment': '',
              'children': [],
              'mainChildId': null,
            },
          ],
        });
      default:
        return _FakeHttpClientResponse(404, {
          'ok': false,
          'code': 'not_found',
          'message': 'Not found',
        });
    }
  }
}

class _FakeOnlineRecordHttpClient extends Fake implements HttpClient {
  _FakeOnlineRecordHttpClient(this.factory);

  final _FakeOnlineRecordHttpClientFactory factory;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    return _FakeHttpClientRequest(factory, url);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeHttpClientRequest extends Fake implements HttpClientRequest {
  _FakeHttpClientRequest(this.factory, this.url);

  final _FakeOnlineRecordHttpClientFactory factory;
  final Uri url;
  final _headers = _FakeHttpHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<HttpClientResponse> close() async {
    return factory.responseFor(url, _headers.value('x-access-key'));
  }
}

class _FakeHttpHeaders extends Fake implements HttpHeaders {
  final _values = <String, String>{};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = value.toString();
  }

  @override
  String? value(String name) => _values[name.toLowerCase()];
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this.statusCode, Map<String, Object?> body)
    : _bytes = utf8.encode(jsonEncode(body));

  final List<int> _bytes;

  @override
  final int statusCode;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_bytes).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ThrowingOnlineRecordRepository implements OnlineRecordRepository {
  static final _updatedAt = DateTime.parse('2026-06-13T12:00:00+08:00');

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    return [
      OnlineRecordCategory(
        id: 'cat-error',
        title: '\u9519\u8bef\u5206\u7c7b',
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
        id: 'rec-locked',
        categoryId: categoryId,
        title: '\u65e0\u6743\u68cb\u8c31',
        fileName: '\u65e0\u6743\u68cb\u8c31.pfc',
        version: 1,
        checksum: 'sha256:rec-locked-v1',
        sizeBytes: 100,
        accessTier: 'paid',
        entitlementKey: 'paid-library',
        locked: false,
        updatedAt: _updatedAt,
      ),
    ];
  }

  @override
  Future<GameRecord> downloadRecord(String recordId) async {
    throw const OnlineRecordHttpException('record_locked', 'Locked');
  }
}

class _VersionedDownloadRepository implements OnlineRecordRepository {
  _VersionedDownloadRepository({required this.version});

  static final _updatedAt = DateTime.parse('2026-06-13T12:00:00+08:00');

  final int version;
  int downloadCount = 0;
  final List<String> downloadedRecordIds = [];

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    return [
      OnlineRecordCategory(
        id: 'cat-versioned',
        title: '\u7248\u672c\u6d4b\u8bd5\u5206\u7c7b',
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
        title: '\u7248\u672c\u6d4b\u8bd5\u68cb\u8c31',
        fileName: '\u7248\u672c\u6d4b\u8bd5\u68cb\u8c31.pfc',
        version: version,
        checksum: 'sha256:rec-versioned-001-v$version',
        sizeBytes: 1684,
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
    downloadedRecordIds.add(recordId);
    return _subscriptionRecord(remoteRecordId: recordId, version: version);
  }
}

GameRecord _subscriptionRecord({
  required String remoteRecordId,
  required int version,
}) {
  final tree = GameRecordTree.initial(
    FenCodec.parse(pikafishStartingFen),
  ).addMove('h2e2').rename('\u7248\u672c\u6d4b\u8bd5\u68cb\u8c31');
  return tree.record.copyWith(
    source: 'subscription',
    remoteRecordId: remoteRecordId,
    remoteCategoryId: 'cat-versioned',
    remoteVersion: version,
    remoteChecksum: 'sha256:$remoteRecordId-v$version',
    downloadedAt: DateTime.parse('2026-06-13T12:00:00+08:00'),
  );
}
