import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';
import 'package:pikafish_mobile/features/game_record/application/game_record_controller.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';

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

    expect(find.text('局面 & 棋谱 >'), findsOneWidget);

    await tester.tap(find.text('局面 & 棋谱 >'));
    await tester.pumpAndSettle();

    expect(find.text('复制局面'), findsOneWidget);
    expect(find.text('复制棋谱'), findsOneWidget);
    expect(find.text('粘贴 局面/棋谱'), findsOneWidget);
    expect(find.text('打开棋谱'), findsOneWidget);
    expect(find.text('保存棋谱'), findsOneWidget);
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
    final resetButtonFinder = find.ancestor(
      of: find.byTooltip('新建局面'),
      matching: find.byType(IconButton),
    );
    final resetButton = tester.widget<IconButton>(resetButtonFinder);
    expect(resetButton.onPressed, isNotNull);
    await _runActionAndWait(
      tester,
      resetButton.onPressed!,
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
}

Future<void> _openGameRecordSubmenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('设置'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('局面 & 棋谱 >'));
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
  final topLeft = tester.getTopLeft(boardFinder);
  final size = tester.getSize(boardFinder);
  final layout = XiangqiBoardLayout.fromSize(size);
  return topLeft + layout.intersection(square.file, square.rank);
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
