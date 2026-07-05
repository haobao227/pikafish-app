import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/core/protocol/ws_client.dart';
import 'package:pikafish_mobile/features/analysis/presentation/analysis_panel.dart';
import 'package:pikafish_mobile/features/board/domain/board_theme.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';
import 'package:pikafish_mobile/features/engine_play/domain/engine_play_settings.dart';
import 'package:pikafish_mobile/features/game_record/application/game_record_controller.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';
import 'package:pikafish_mobile/features/opening_book/data/cloud_opening_book_repository.dart';
import 'package:pikafish_mobile/features/opening_book/domain/opening_book_candidate.dart';
import 'package:pikafish_mobile/features/settings/application/settings_controller.dart';
import 'package:pikafish_mobile/features/sound/domain/sound_effect_player.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('engine play settings reserve future control hooks', () {
    const settings = EnginePlaySettings.defaults();

    expect(settings.moveDelay, Duration.zero);
    expect(settings.difficulty, EngineDifficultyPreset.fullStrength);
    expect(settings.handicap, EngineHandicapPreset.none);
    expect(settings.undoPolicy, EngineUndoPolicy.unrestricted);
  });

  testWidgets('shows analysis screen prototype', (WidgetTester tester) async {
    await tester.pumpWidget(const PikafishApp());

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      '\u5f08\u8c61',
    );
    expect(find.byTooltip('\u8bbe\u7f6e'), findsOneWidget);
    expect(find.byTooltip('\u65b0\u5efa\u5c40\u9762'), findsOneWidget);
    expect(
      find.byTooltip('\u5f15\u64ce\u6301\u7ea2\uff08\u4e0b\u4e00\u6b65\uff09'),
      findsOneWidget,
    );
    expect(
      find.byTooltip('\u5f15\u64ce\u6301\u9ed1\uff08\u4e0b\u4e00\u6b65\uff09'),
      findsOneWidget,
    );
    expect(find.byTooltip('\u5f00\u59cb\u5206\u6790'), findsOneWidget);
    expect(find.byTooltip('\u4e0a\u4e00\u6b65'), findsOneWidget);
    expect(find.byTooltip('\u4e0b\u4e00\u6b65'), findsOneWidget);
    expect(find.byTooltip('\u5feb\u901f\u51fa\u62db'), findsOneWidget);
    expect(find.byTooltip('\u53d8\u62db'), findsOneWidget);
    expect(find.byTooltip('\u6362\u4f4d\u7f6e'), findsOneWidget);
    expect(_assetImageCount(tester, 'assets/themes/wood2/board/board.png'), 1);
    expect(_assetImageCount(tester, 'assets/themes/wood2/pieces/rr.png'), 2);
    expect(find.textContaining('\u6df1\u5ea6'), findsOneWidget);
    expect(find.text('\u6682\u65e0\u5206\u6790'), findsOneWidget);
  });

  testWidgets('uses B+ fixed-size toolbar buttons', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    final toolbarKeys = [
      'toolbar_menu',
      'toolbar_new_position',
      'toolbar_engine_red',
      'toolbar_engine_black',
      'toolbar_analysis',
      'toolbar_previous',
      'toolbar_next',
      'toolbar_quick_move',
      'toolbar_variation',
      'toolbar_flip_board',
    ];

    for (final key in toolbarKeys) {
      final finder = find.byKey(ValueKey(key));
      expect(finder, findsOneWidget);
      final size = tester.getSize(finder);
      expect(size.width, 34);
      expect(size.height, 34);
    }
  });

  testWidgets('distributes top toolbar across portrait width', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    final firstRect = tester.getRect(
      find.byKey(const ValueKey('toolbar_menu')),
    );
    final lastRect = tester.getRect(
      find.byKey(const ValueKey('toolbar_flip_board')),
    );

    expect(tester.takeException(), isNull);
    expect(firstRect.left, lessThanOrEqualTo(4));
    expect(393 - lastRect.right, lessThanOrEqualTo(4));
  });

  testWidgets('uses side-by-side layout in landscape', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 360));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    final boardRect = _boardViewportRect(tester);
    final panelRect = tester.getRect(find.byType(AnalysisPanel));

    expect(tester.takeException(), isNull);
    expect(panelRect.left, greaterThan(boardRect.right));
    expect(boardRect.height, lessThanOrEqualTo(320));
  });

  testWidgets('keeps the top controls compact in landscape', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 360));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    final appBarSize = tester.getSize(find.byType(AppBar));

    expect(tester.takeException(), isNull);
    expect(appBarSize.height, lessThanOrEqualTo(52));
    expect(find.byTooltip('\u5f00\u59cb\u5206\u6790'), findsOneWidget);
    expect(find.byTooltip('\u65b0\u5efa\u5c40\u9762'), findsOneWidget);
    expect(find.byTooltip('\u8bbe\u7f6e'), findsOneWidget);
  });

  testWidgets('uses dense analysis tabs in landscape', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 360));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('\u601d\u8003'), findsOneWidget);
    expect(find.text('\u5bfc\u822a'), findsOneWidget);
    expect(find.text('\u5f00\u5c40\u5e93'), findsOneWidget);
    expect(find.text('\u8d8b\u52bf\u56fe'), findsNothing);
    expect(find.text('\u7528\u65f6'), findsNothing);
  });

  testWidgets('keeps the main screen usable on small phones', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    final boardRect = _boardViewportRect(tester);
    final panelRect = tester.getRect(find.byType(AnalysisPanel));

    expect(tester.takeException(), isNull);
    expect(boardRect.width, lessThanOrEqualTo(320));
    expect(panelRect.top, greaterThanOrEqualTo(boardRect.bottom));
  });

  testWidgets('uses near edge-to-edge board width in portrait', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    final boardRect = _boardViewportRect(tester);

    expect(tester.takeException(), isNull);
    expect(boardRect.left, lessThanOrEqualTo(1));
    expect(430 - boardRect.right, lessThanOrEqualTo(1));
  });

  testWidgets('uses dense analysis tabs on small phones', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('\u601d\u8003'), findsOneWidget);
    expect(find.text('\u5bfc\u822a'), findsOneWidget);
    expect(find.text('\u5f00\u5c40\u5e93'), findsOneWidget);
  });

  testWidgets('opens opening book settings from settings sheet', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(find.text('\u5f00\u5c40\u5e93\u8bbe\u7f6e'), findsOneWidget);
    await tester.tap(find.text('\u5f00\u5c40\u5e93\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('\u5f00\u5c40\u5e93\u8bbe\u7f6e'), findsOneWidget);
    expect(
      find.text('\u4f7f\u7528\u4e91\u5f15\u64ce\u5f00\u5c40\u5e93'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('opening_book_cloud_url')),
      findsOneWidget,
    );
  });

  testWidgets('keeps saved opening book out-of-book ply when reopened', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final settingsController = SettingsController(LocalStore(preferences));
    await settingsController.load();

    await tester.pumpWidget(
      PikafishApp(settingsController: settingsController),
    );

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5f00\u5c40\u5e93\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('opening_book_out_of_book_ply_limit')),
      '7',
    );
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(
      settingsController.settings.openingBookSettings.outOfBookPlyLimit,
      7,
    );

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5f00\u5c40\u5e93\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('opening_book_out_of_book_ply_limit')),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.controller.text, '7');
  });

  testWidgets('previews opening book candidate on board without moving', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: client,
        openingBookRepository: _FakeCloudOpeningBookRepository([
          const OpeningBookCandidate(
            move: 'c3c4',
            rawScore: '1',
            scoreCp: 1,
            rank: 2,
            winrate: 50.08,
            note: '! (44-02)',
          ),
        ]),
      ),
    );

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    await tester.tap(find.text('\u5f00\u5c40\u5e93'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('opening_book_candidate_c3c4')));
    await tester.pump();

    final board = _currentBoard(tester);
    expect(board.arrows, hasLength(1));
    expect(board.arrows.single.from, const BoardSquare(2, 6));
    expect(board.arrows.single.to, const BoardSquare(2, 5));
    expect(
      board.position.pieceAt(2, 6),
      const Piece(PieceColor.red, PieceRole.pawn),
    );
    expect(board.position.pieceAt(2, 5), isNull);

    await tester.tap(find.text('\u601d\u8003'));
    await tester.pump();

    expect(_currentBoard(tester).arrows, isEmpty);
  });

  testWidgets('keeps settings usable on small phones', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8054\u7f51\u6ce8\u518c'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('\u8054\u7f51\u6ce8\u518c'), findsWidgets);
    expect(find.byKey(const ValueKey('settings_server_url')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings_access_key')), findsOneWidget);
    expect(find.text('\u6821\u9a8c Key'), findsOneWidget);
    expect(find.text('\u4fdd\u5b58'), findsOneWidget);
  });

  testWidgets('keeps position editor usable on small phones', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('\u7f16\u8f91\u5c40\u9762'), findsOneWidget);
    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('\u7c98\u8d34\u5c40\u9762'), findsOneWidget);
  });

  testWidgets('position editor uses full-width board and bottom actions', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    final boardRect = tester.getRect(find.byType(BoardView));

    expect(appBar.actions, isNull);
    expect(boardRect.left, lessThanOrEqualTo(1));
    expect(430 - boardRect.right, lessThanOrEqualTo(1));
    expect(
      find.text(
        '\u9009\u4e2d\u68cb\u5b50\u540e,\u70b9\u51fb\u4e0b\u65b9\u68cb\u76d2,\u53ef\u4ee5\u79fb\u9664\u8be5\u68cb\u5b50\u3002',
      ),
      findsOneWidget,
    );
    expect(find.text('\u6062\u590d\u8d77\u59cb\u5c40\u9762'), findsOneWidget);
    expect(find.text('\u6e05\u7a7a\u68cb\u76d8'), findsOneWidget);
    expect(find.text('\u7c98\u8d34\u5c40\u9762'), findsOneWidget);
    expect(find.byTooltip('\u79fb\u9664'), findsNothing);
    expect(find.text('\u4fdd\u5b58'), findsOneWidget);
    expect(find.text('\u53d6\u6d88'), findsOneWidget);
  });

  testWidgets(
    'position editor removes a selected board piece from tray blank',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(const PikafishApp());
      await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
      await tester.pumpAndSettle();

      await tester.tapAt(_boardPoint(tester, const BoardSquare(0, 9)));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('position_editor_piece_box_blank')),
      );
      await tester.pump();

      expect(_currentBoard(tester).position.pieceAt(0, 9), isNull);
    },
  );

  testWidgets('clear board keeps both kings on their starting squares', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('\u6e05\u7a7a\u68cb\u76d8'));
    await tester.pump();

    final position = _currentBoard(tester).position;
    expect(
      position.pieceAt(4, 0),
      const Piece(PieceColor.black, PieceRole.king),
    );
    expect(position.pieceAt(4, 9), const Piece(PieceColor.red, PieceRole.king));
    expect(position.pieceAt(0, 0), isNull);
    expect(position.pieceAt(0, 9), isNull);
  });

  testWidgets('cancel leaves the original position unchanged', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('\u6e05\u7a7a\u68cb\u76d8'));
    await tester.pump();
    await tester.tap(find.text('\u53d6\u6d88'));
    await tester.pumpAndSettle();

    final position = _currentBoard(tester).position;
    expect(position.pieceAt(0, 9), const Piece(PieceColor.red, PieceRole.rook));
    expect(
      position.pieceAt(0, 0),
      const Piece(PieceColor.black, PieceRole.rook),
    );
  });

  testWidgets('uses a larger side-by-side position editor in landscape', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 360));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();

    final boardRect = tester.getRect(find.byType(BoardView));
    final turnSelectorRect = tester.getRect(
      find.byType(SegmentedButton<SideToMove>),
    );

    expect(tester.takeException(), isNull);
    expect(boardRect.width, greaterThan(220));
    expect(turnSelectorRect.left, greaterThan(boardRect.right));
  });

  testWidgets('opens the toolbar settings menu', (WidgetTester tester) async {
    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(find.text('\u8fde\u63a5'), findsNothing);
    expect(find.text('\u8fde\u63a5\u8bca\u65ad'), findsOneWidget);
    expect(find.text('\u8054\u7f51\u6ce8\u518c'), findsOneWidget);
    expect(find.text('\u68cb\u76d8\u68cb\u5b50\u6837\u5f0f'), findsOneWidget);
    expect(find.text('\u8bbe\u7f6e'), findsOneWidget);
    expect(find.text('\u5c40\u9762 & \u68cb\u8c31'), findsOneWidget);
    expect(find.text('\u91cd\u65b0\u5f00\u59cb'), findsWidgets);
    expect(
      find.text('\u8fde\u63a5\u60ac\u6d6e\u5de5\u5177\u680f'),
      findsNothing,
    );
    expect(find.text('\u6d4f\u89c8\u672c\u5c40'), findsNothing);
    expect(find.text('Language'), findsNothing);
    expect(find.text('\u5b66\u6821'), findsNothing);

    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(find.text('\u5f15\u64ce\u5207\u6362'), findsOneWidget);
    expect(find.text('\u672c\u5730\u5f15\u64ce\u8bca\u65ad'), findsOneWidget);
    expect(find.text('\u5f00\u5c40\u5e93\u8bbe\u7f6e'), findsOneWidget);
    expect(find.text('\u5176\u4ed6\u8bbe\u7f6e'), findsOneWidget);
    expect(find.text('\u624b\u673a\u6743\u9650\u8bbe\u7f6e'), findsOneWidget);
  });

  testWidgets('opens toolbar submenu and reuses toolbar actions', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(PikafishApp(analysisClient: client));

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5de5\u5177\u680f'));
    await tester.pumpAndSettle();

    expect(find.text('\u91cd\u65b0\u5f00\u59cb'), findsWidgets);
    expect(find.text('\u7535\u8111\u6267\u7ea2'), findsOneWidget);
    expect(find.text('\u7535\u8111\u6267\u9ed1'), findsOneWidget);
    expect(find.text('\u5206\u6790\u6a21\u5f0f'), findsOneWidget);
    expect(find.text('\u540e\u9000'), findsOneWidget);
    expect(find.text('\u524d\u8fdb'), findsOneWidget);
    expect(find.text('\u7acb\u523b\u51fa\u62db'), findsOneWidget);
    expect(find.text('\u53d8\u62db'), findsOneWidget);
    expect(find.text('\u4e0a\u4e0b\u7ffb\u8f6c\u68cb\u76d8'), findsOneWidget);

    await tester.tap(find.text('\u5206\u6790\u6a21\u5f0f'));
    await tester.pump();

    expect(client.commands.single, {
      'type': 'start_analysis',
      'fen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      'multipv': 3,
    });
  });

  testWidgets('photo recognition shell shows source picker and camera tip', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u62cd\u7167\u8bc6\u522b'));
    await tester.pumpAndSettle();

    expect(find.text('\u8bf7\u9009\u62e9'), findsOneWidget);
    expect(find.text('\u62cd\u7167'), findsOneWidget);
    expect(find.text('\u56fe\u5e93\u9009\u62e9'), findsOneWidget);
    expect(find.text('\u53d6\u6d88'), findsOneWidget);

    await tester.tap(find.text('\u62cd\u7167'));
    await tester.pump();

    expect(
      find.text(
        '\u62cd\u7167\u8bc6\u522b\u4f1a\u5728\u4e0b\u4e00\u9636\u6bb5\u63a5\u5165\uff0c\u8bf7\u5148\u4ece\u56fe\u5e93\u9009\u62e9\u622a\u56fe',
      ),
      findsOneWidget,
    );
    expect(find.text('\u7f16\u8f91\u5c40\u9762'), findsNothing);
  });

  testWidgets(
    'photo recognition keeps gallery flow available without model runner',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(const PikafishApp());

      await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u62cd\u7167\u8bc6\u522b'));
      await tester.pumpAndSettle();

      expect(find.text('\u56fe\u5e93\u9009\u62e9'), findsOneWidget);
      expect(find.text('\u62cd\u7167'), findsOneWidget);
    },
  );

  testWidgets('opens connection diagnostics from the toolbar menu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const PikafishApp(
        serverUrl: 'ws://192.168.1.10:8787',
        accessKey: 'server-key',
      ),
    );

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8fde\u63a5\u8bca\u65ad'));
    await tester.pumpAndSettle();

    expect(find.text('\u8fde\u63a5\u8bca\u65ad'), findsOneWidget);
    expect(find.text('ws://192.168.1.10:8787'), findsOneWidget);
    expect(find.text('\u5f00\u59cb\u8bca\u65ad'), findsOneWidget);
  });

  testWidgets('switches board theme from the toolbar submenu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u68cb\u76d8\u68cb\u5b50\u6837\u5f0f'));
    await tester.pumpAndSettle();

    expect(find.text('01_wood2'), findsOneWidget);
    expect(find.text('02_default'), findsOneWidget);
    expect(find.text('04_trial'), findsOneWidget);
    expect(find.text('05_wood'), findsOneWidget);

    await tester.tap(find.text('02_default'));
    await tester.pumpAndSettle();

    expect(_currentBoard(tester).boardThemeId, 'default');
    expect(
      _assetImageCount(tester, 'assets/themes/default/board/board.png'),
      1,
    );
  });

  testWidgets('zooms wood2 board visuals without changing screen width', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u68cb\u76d8\u68cb\u5b50\u6837\u5f0f'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('01_wood2'));
    await tester.pumpAndSettle();

    final boardRect = tester.getRect(find.byType(BoardView));

    expect(tester.takeException(), isNull);
    expect(boardRect.left, lessThanOrEqualTo(1));
    expect(393 - boardRect.right, lessThanOrEqualTo(1));
    expect(
      find.byKey(const ValueKey('wood2_board_visual_zoom')),
      findsOneWidget,
    );

    final wood2Zoom = find.byKey(const ValueKey('wood2_board_visual_zoom'));
    final zoomTransform = tester.widget<Transform>(
      find.descendant(of: wood2Zoom, matching: find.byType(Transform)).first,
    );

    expect(zoomTransform.alignment, Alignment.center);
  });

  testWidgets('opens engine settings from the settings submenu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5f15\u64ce\u5207\u6362'));
    await tester.pumpAndSettle();

    expect(find.text('\u5f15\u64ce\u5207\u6362'), findsOneWidget);
    expect(find.text('\u5206\u6790\u6765\u6e90'), findsOneWidget);
    expect(find.text('\u7ebf\u4e0a\u5f15\u64ce'), findsOneWidget);
    expect(find.text('\u672c\u5730\u5f15\u64ce'), findsOneWidget);
    expect(find.text('\u7ebf\u4e0a\u5f15\u64ce\u8bbe\u7f6e'), findsOneWidget);
    expect(find.text('\u4fdd\u5b58\u8bbe\u7f6e'), findsOneWidget);
  });

  testWidgets('saves local engine source and performance settings', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    final onlineClient = _FakeAnalysisClient();
    final localClient = _FakeAnalysisClient();
    addTearDown(onlineClient.close);
    addTearDown(localClient.close);

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: onlineClient,
        localAnalysisClientFactory: (_) => localClient,
      ),
    );

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5f15\u64ce\u5207\u6362'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('\u672c\u5730\u5f15\u64ce'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('local_engine_threads_2')));
    await tester.tap(find.byKey(const ValueKey('local_engine_hash_mb_32')));
    await tester.tap(
      find.byKey(const ValueKey('local_engine_move_time_seconds_5')),
    );
    await tester.tap(find.byKey(const ValueKey('local_engine_max_depth_20')));
    await tester.tap(find.byKey(const ValueKey('local_engine_ponder')));
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(onlineClient.commands, isEmpty);
    expect(localClient.connectedUri, Uri.parse('local://pikafish'));
    expect(localClient.commands.single, {
      'type': 'start_analysis',
      'fen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      'multipv': 3,
    });
  });

  testWidgets('opens other settings from the settings submenu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5176\u4ed6\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(find.text('\u5df1\u65b9\u7bad\u5934\u989c\u8272'), findsOneWidget);
    expect(find.text('\u4fdd\u5b58\u8bbe\u7f6e'), findsOneWidget);
  });

  testWidgets('opens local engine diagnostics from the settings submenu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u672c\u5730\u5f15\u64ce\u8bca\u65ad'));
    await tester.pumpAndSettle();

    expect(find.text('\u672c\u5730\u5f15\u64ce\u8bca\u65ad'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('local_engine_diagnostics_run')),
      findsOneWidget,
    );
  });

  testWidgets('uses own and opponent colors for only the best pv arrows', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(PikafishApp(analysisClient: client));

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5176\u4ed6\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    _tapInkWellDirectly(
      tester,
      find.byKey(const ValueKey('own_arrow_color_0xffef4444')),
    );
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    client.emit(
      _analysisUpdateFromLines([
        ['h2e2', 'h9g7', 'b0c2'],
        ['b2e2'],
        ['h0h1'],
      ]),
    );
    await tester.pump();

    final board = _currentBoard(tester);
    expect(board.arrows, hasLength(2));
    expect(board.arrows.first.from, const BoardSquare(7, 7));
    expect(board.arrows.first.to, const BoardSquare(4, 7));
    expect(board.arrows.first.color, const Color(0xFFEF4444));
    expect(board.arrows[1].from, const BoardSquare(7, 0));
    expect(board.arrows[1].to, const BoardSquare(6, 2));
    expect(board.arrows[1].color, const Color(0xFF1D4ED8));
  });

  testWidgets('can hide analysis move hint arrows from other settings', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(PikafishApp(analysisClient: client));

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5176\u4ed6\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('move_hint_display_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u4e0d\u663e\u793a').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    client.emit(
      _analysisUpdateFromLines([
        ['h2e2', 'h9g7'],
      ]),
    );
    await tester.pump();

    expect(_currentBoard(tester).arrows, isEmpty);
  });

  testWidgets('hides stale analysis arrows when analysis is stopped', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(PikafishApp(analysisClient: client));

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    client.emit(
      _analysisUpdateFromLines([
        ['h2e2', 'h9g7'],
      ]),
    );
    await tester.pump();

    expect(_currentBoard(tester).arrows, isNotEmpty);

    await tester.tap(find.byTooltip('\u505c\u6b62\u5206\u6790'));
    await tester.pump();

    expect(_currentBoard(tester).arrows, isEmpty);
    expect(find.textContaining('\u6df1\u5ea6: 12'), findsWidgets);
  });

  testWidgets('new position resets the board and stops analysis', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(analysisClient: client));
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    client.emit(_analysisUpdate(['h2e2']));
    await tester.pump();
    expect(find.textContaining('\u6df1\u5ea6: 12'), findsWidgets);

    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    await tester.tap(find.byTooltip('\u65b0\u5efa\u5c40\u9762'));
    await tester.pump();

    final boardView = _currentBoard(tester);
    expect(
      boardView.position.pieceAt(7, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
    expect(boardView.position.pieceAt(4, 6)?.role, PieceRole.pawn);
    expect(boardView.position.pieceAt(4, 7), isNull);
    expect(client.commands.last, {'type': 'stop_analysis'});
    expect(find.textContaining('\u6df1\u5ea6: 12'), findsNothing);
    expect(find.text('\u6682\u65e0\u5206\u6790'), findsOneWidget);
  });

  testWidgets('plays capture sound effect when sound is enabled', (
    WidgetTester tester,
  ) async {
    final soundPlayer = _FakeSoundEffectPlayer();
    final root = Directory.systemTemp.createTempSync('pikafish_sound_test_');
    addTearDown(() async {
      await root.delete(recursive: true);
    });
    final controller = GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse('4k4/9/9/9/9/p8/4P4/9/9/R3K4 w'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PikafishApp(
        gameRecordController: controller,
        soundEffectPlayer: soundPlayer,
      ),
    );

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u5176\u4ed6\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings_sound_enabled')));
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    await tester.tapAt(_boardPoint(tester, const BoardSquare(0, 9)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(0, 5)));
    await tester.pump();

    expect(soundPlayer.moveCount, 0);
    expect(soundPlayer.captureCount, 1);
  });

  testWidgets('previous and next navigate move history and update analysis', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(analysisClient: client));
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    await tester.tap(find.byTooltip('\u4e0a\u4e00\u6b65'));
    await tester.pump();

    expect(
      _currentBoard(tester).position.pieceAt(7, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
    expect(client.commands.last['type'], 'update_position');
    expect(client.commands.last['fen'], contains(' w'));

    await tester.tap(find.byTooltip('\u4e0b\u4e00\u6b65'));
    await tester.pump();

    expect(
      _currentBoard(tester).position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
    expect(client.commands.last['type'], 'update_position');
    expect(client.commands.last['fen'], contains(' b'));
  });

  testWidgets('quick move and variation apply engine candidate moves', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(analysisClient: client));
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    client.emit(_analysisUpdate(['h2e2', 'b2e2']));
    await tester.pump();

    await tester.tap(find.byTooltip('\u5feb\u901f\u51fa\u62db'));
    await tester.pump();

    expect(
      _currentBoard(tester).position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );

    await tester.tap(find.byTooltip('\u65b0\u5efa\u5c40\u9762'));
    await tester.pump();
    client.emit(_analysisUpdate(['h2e2', 'b2e2']));
    await tester.pump();
    await tester.tap(find.byTooltip('\u53d8\u62db'));
    await tester.pump();

    expect(_currentBoard(tester).position.pieceAt(1, 7), isNull);
    expect(
      _currentBoard(tester).position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
  });

  testWidgets('flip position changes board display only', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());

    expect(_currentBoard(tester).flipped, isFalse);
    final beforeFenSide = _currentBoard(tester).position.sideToMove;

    await tester.tap(find.byTooltip('\u6362\u4f4d\u7f6e'));
    await tester.pump();

    expect(_currentBoard(tester).flipped, isTrue);
    expect(_currentBoard(tester).position.sideToMove, beforeFenSide);
  });

  testWidgets('flipping board refreshes active analysis for bottom side view', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(PikafishApp(analysisClient: client));

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    client.emit(
      AnalysisUpdate(
        fen: pikafishStartingFen,
        maxDepth: 24,
        elapsedMs: 5300,
        nps: 3932000,
        lines: [
          AnalysisLineDto(
            multipv: 1,
            depth: 24,
            scoreCp: 324,
            pv: ['h2e2'],
            pvCn: ['\u70ae\u4e8c\u5e73\u4e94'],
            arrows: [],
            raw: 'info depth 24 multipv 1 score cp 324 pv h2e2',
          ),
        ],
      ),
    );
    await tester.pump();

    expect(
      find.textContaining('\u5206\u6570: 324  \u5927\u4f18'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('\u6362\u4f4d\u7f6e'));
    await tester.pump();

    expect(_currentBoard(tester).flipped, isTrue);
    expect(client.commands.last, {
      'type': 'update_position',
      'fen': pikafishStartingFen,
    });
    expect(find.text('\u6682\u65e0\u5206\u6790'), findsOneWidget);

    client.emit(
      AnalysisUpdate(
        fen: pikafishStartingFen,
        maxDepth: 24,
        elapsedMs: 5400,
        nps: 3932000,
        lines: [
          AnalysisLineDto(
            multipv: 1,
            depth: 24,
            scoreCp: 324,
            pv: ['h2e2'],
            pvCn: ['\u70ae\u4e8c\u5e73\u4e94'],
            arrows: [],
            raw: 'info depth 24 multipv 1 score cp 324 pv h2e2',
          ),
        ],
      ),
    );
    await tester.pump();

    expect(
      find.textContaining('\u5206\u6570: -324  \u5927\u52a3'),
      findsOneWidget,
    );
  });

  testWidgets('engine red starts analysis and auto plays best move', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(analysisClient: client));

    await tester.tap(
      find.byTooltip('\u5f15\u64ce\u6301\u7ea2\uff08\u4e0b\u4e00\u6b65\uff09'),
    );
    await tester.pump();

    expect(client.commands.single, {
      'type': 'start_analysis',
      'fen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      'multipv': 3,
    });

    client.emit(_analysisUpdate(['h2e2']));
    await tester.pump();

    expect(
      _currentBoard(tester).position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
    expect(_currentBoard(tester).position.sideToMove, SideToMove.black);
    expect(client.commands.last['type'], 'update_position');
    expect(client.commands.last['fen'], contains(' b'));
  });

  testWidgets('engine side pieces cannot be moved manually', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(analysisClient: client));
    await tester.tap(
      find.byTooltip('\u5f15\u64ce\u6301\u7ea2\uff08\u4e0b\u4e00\u6b65\uff09'),
    );
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    expect(
      _currentBoard(tester).position.pieceAt(7, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
    expect(_currentBoard(tester).position.pieceAt(4, 7), isNull);
  });

  testWidgets('engine black waits for player then auto plays best move', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(analysisClient: client));
    await tester.tap(
      find.byTooltip('\u5f15\u64ce\u6301\u9ed1\uff08\u4e0b\u4e00\u6b65\uff09'),
    );
    await tester.pump();

    expect(client.commands, isEmpty);

    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    final blackTurnFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b';
    expect(client.commands.single, {
      'type': 'start_analysis',
      'fen': blackTurnFen,
      'multipv': 3,
    });

    client.emit(_analysisUpdate(['b7e7'], fen: blackTurnFen));
    await tester.pump();

    expect(_currentBoard(tester).position.pieceAt(1, 2), isNull);
    expect(
      _currentBoard(tester).position.pieceAt(4, 2),
      const Piece(PieceColor.black, PieceRole.cannon),
    );
    expect(_currentBoard(tester).position.sideToMove, SideToMove.red);
  });

  testWidgets('local engine ponder hits after the predicted player move', (
    WidgetTester tester,
  ) async {
    final client = _FakePonderAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      PikafishApp(localAnalysisClientFactory: (_) => client),
    );
    await _selectLocalEngineWithPonder(tester);

    await tester.tap(
      find.byTooltip('\u5f15\u64ce\u6301\u9ed1\uff08\u4e0b\u4e00\u6b65\uff09'),
    );
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    const blackTurnFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b';
    client.emit(
      _analysisUpdateFromLines([
        ['b7e7', 'b0c2'],
      ], fen: blackTurnFen),
    );
    await tester.pump();

    expect(client.commands.last['type'], 'start_ponder');

    await tester.tapAt(_boardPoint(tester, const BoardSquare(1, 9)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(2, 7)));
    await tester.pump();

    expect(client.commands.last, {
      'type': 'ponderhit',
      'fen': 'rnbakabnr/9/4c2c1/p1p1p1p1p/9/9/P1P1P1P1P/1CN1C4/9/R1BAKABNR b',
    });
    expect(_currentBoard(tester).arrows, isEmpty);
  });

  testWidgets('hides analysis arrows when update fen is stale', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(analysisClient: client));
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    client.emit(
      _analysisUpdateFromLines([
        ['h2e2', 'h9g7'],
      ], fen: 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b'),
    );
    await tester.pump();

    expect(_currentBoard(tester).arrows, isEmpty);
  });

  testWidgets('local engine ponder miss stops and restarts analysis', (
    WidgetTester tester,
  ) async {
    final client = _FakePonderAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      PikafishApp(localAnalysisClientFactory: (_) => client),
    );
    await _selectLocalEngineWithPonder(tester);

    await tester.tap(
      find.byTooltip('\u5f15\u64ce\u6301\u9ed1\uff08\u4e0b\u4e00\u6b65\uff09'),
    );
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    const blackTurnFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b';
    client.emit(
      _analysisUpdateFromLines([
        ['b7e7', 'b0c2'],
      ], fen: blackTurnFen),
    );
    await tester.pump();

    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 9)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(6, 7)));
    await tester.pump();

    expect(
      client.commands.map((command) => command['type']).toList(),
      containsAllInOrder(['start_ponder', 'stop_ponder', 'start_analysis']),
    );
    expect(client.commands.last['fen'], contains(' b'));
  });

  testWidgets('starts and stops remote analysis from the app bar', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: client,
        serverUrl: 'ws://10.0.2.2:8787',
        accessKey: 'local-test-key',
      ),
    );

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(client.connectedUri, Uri.parse('ws://10.0.2.2:8787'));
    expect(client.connectedAccessKey, 'local-test-key');
    expect(client.commands.single, {
      'type': 'start_analysis',
      'fen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      'multipv': 3,
    });

    await tester.tap(find.byTooltip('\u505c\u6b62\u5206\u6790'));
    await tester.pump();

    expect(client.commands.last, {'type': 'stop_analysis'});
  });

  testWidgets('blocks self-checking moves with an in-app tip', (
    WidgetTester tester,
  ) async {
    final root = Directory.systemTemp.createTempSync('pikafish_self_check_');
    addTearDown(() async {
      await root.delete(recursive: true);
    });
    final controller = GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse('3rk4/9/9/9/9/9/9/9/9/3cK4 w'),
    );
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(PikafishApp(gameRecordController: controller));

    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 9)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(3, 9)));
    await tester.pump();

    expect(find.text('\u7981\u6b62\u9001\u5c06'), findsOneWidget);
    expect(find.byKey(const ValueKey('in_app_tip')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    final boardView = _currentBoard(tester);
    expect(
      boardView.position.pieceAt(4, 9),
      const Piece(PieceColor.red, PieceRole.king),
    );
    expect(
      boardView.position.pieceAt(3, 9),
      const Piece(PieceColor.black, PieceRole.cannon),
    );
  });

  testWidgets('shows red win terminal message instead of starting analysis', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    final root = Directory.systemTemp.createTempSync('pikafish_red_win_');
    addTearDown(() async {
      await root.delete(recursive: true);
    });
    final controller = GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse('4k4/3PRP3/9/9/9/9/9/9/9/4K4 b'),
    );
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: client,
        gameRecordController: controller,
        serverUrl: 'ws://10.0.2.2:8787',
        accessKey: 'local-test-key',
      ),
    );

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(client.commands, isEmpty);
    expect(
      find.text('\u606d\u559c\u4f60\uff0c\u4f60\u8d62\u4e86\uff01'),
      findsOneWidget,
    );
    expect(find.textContaining('\u5206\u6570: 31999'), findsWidgets);
  });

  testWidgets('shows red loss terminal message instead of starting analysis', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    final root = Directory.systemTemp.createTempSync('pikafish_red_loss_');
    addTearDown(() async {
      await root.delete(recursive: true);
    });
    final controller = GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse('4k4/9/9/9/9/9/9/9/3prp3/4K4 w'),
    );
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: client,
        gameRecordController: controller,
        serverUrl: 'ws://10.0.2.2:8787',
        accessKey: 'local-test-key',
      ),
    );

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(client.commands, isEmpty);
    expect(
      find.text('\u4f60\u8f93\u4e86\uff0c\u8bf7\u518d\u63a5\u518d\u5389\u3002'),
      findsOneWidget,
    );
    expect(find.textContaining('\u5206\u6570: -31999'), findsWidgets);
  });

  testWidgets('offers local engine fallback when online analysis fails', (
    WidgetTester tester,
  ) async {
    final onlineClient = _FakeAnalysisClient(
      connectError: StateError('server offline'),
    );
    final localClient = _FakeAnalysisClient();
    var localFactoryCalls = 0;
    addTearDown(onlineClient.close);
    addTearDown(localClient.close);

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: onlineClient,
        localAnalysisClientFactory: (_) {
          localFactoryCalls += 1;
          return localClient;
        },
      ),
    );

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pumpAndSettle();

    expect(
      find.text('\u7ebf\u4e0a\u5f15\u64ce\u8fde\u63a5\u5931\u8d25'),
      findsOneWidget,
    );
    expect(find.text('\u5207\u5230\u672c\u5730\u5f15\u64ce'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    final fallbackButton = tester.widget<TextButton>(
      find.byKey(const ValueKey('local_engine_fallback_action')),
    );
    fallbackButton.onPressed!();
    await tester.pump();
    await _pumpUntil(tester, () => localClient.connectedUri != null);

    expect(localFactoryCalls, greaterThan(0));
    expect(tester.takeException(), isNull);
    expect(
      localClient.connectAttempts,
      contains(Uri.parse('local://pikafish')),
    );
    expect(localClient.connectedUri, Uri.parse('local://pikafish'));
    expect(localClient.commands.single['type'], 'start_analysis');
  });

  testWidgets('registration keeps online analysis in multi candidate mode', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: client,
        serverUrl: 'ws://10.0.2.2:8787',
        accessKey: 'local-test-key',
      ),
    );

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8054\u7f51\u6ce8\u518c'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings_threads')), findsNothing);
    expect(find.byKey(const ValueKey('settings_hash_mb')), findsNothing);
    await tester.tap(find.text('\u4fdd\u5b58'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(client.commands.single, {
      'type': 'start_analysis',
      'fen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      'multipv': 3,
    });
  });

  testWidgets('saves server connection from registration settings', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: client,
        serverUrl: 'ws://10.0.2.2:8787',
        accessKey: 'local-test-key',
      ),
    );

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u8054\u7f51\u6ce8\u518c'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settings_server_url')),
      'ws://192.168.1.99:8787',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings_access_key')),
      'server-key',
    );
    expect(find.byKey(const ValueKey('settings_threads')), findsNothing);
    expect(find.byKey(const ValueKey('settings_hash_mb')), findsNothing);
    await tester.tap(find.text('\u4fdd\u5b58'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(client.connectedUri, Uri.parse('ws://192.168.1.99:8787'));
    expect(client.connectedAccessKey, 'server-key');
    expect(client.commands.single['multipv'], 3);
  });

  testWidgets(
    'reconnects online analysis with a saved user key after auth error',
    (WidgetTester tester) async {
      final client = _FakeAnalysisClient();
      addTearDown(client.close);

      await tester.pumpWidget(
        PikafishApp(
          analysisClient: client,
          serverUrl: 'ws://10.0.2.2:8787',
          accessKey: 'old-key',
        ),
      );

      await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
      await tester.pump();
      client.emit(
        const AnalysisError(
          code: 'AUTH_REQUIRED',
          message: 'Unauthorized websocket client',
        ),
      );
      await tester.pump();

      expect(find.text('当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置'), findsOneWidget);
      expect(find.byTooltip('\u5f00\u59cb\u5206\u6790'), findsOneWidget);

      await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('\u8054\u7f51\u6ce8\u518c'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('settings_access_key')),
        'new-online-key',
      );
      await tester.tap(find.text('\u4fdd\u5b58'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
      await tester.pump();

      expect(client.connectAttempts, hasLength(2));
      expect(client.connectedAccessKey, 'new-online-key');
      expect(client.commands, hasLength(2));
    },
  );

  testWidgets('new position dismisses a stale analysis error', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);

    await tester.pumpWidget(PikafishApp(analysisClient: client));
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();
    client.emit(
      const AnalysisError(
        code: 'AUTH_REQUIRED',
        message: 'Unauthorized websocket client',
      ),
    );
    await tester.pump();

    expect(find.text('\u5206\u6790\u9519\u8bef'), findsOneWidget);

    await tester.tap(find.byTooltip('\u65b0\u5efa\u5c40\u9762'));
    await tester.pump();

    expect(find.text('\u5206\u6790\u9519\u8bef'), findsNothing);
  });

  testWidgets('pushes a new fen after moving while analysis is active', (
    WidgetTester tester,
  ) async {
    final client = _FakeAnalysisClient();
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      PikafishApp(
        analysisClient: client,
        serverUrl: 'ws://10.0.2.2:8787',
        accessKey: 'local-test-key',
      ),
    );
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    expect(client.commands.last, {
      'type': 'update_position',
      'fen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b',
    });
  });

  testWidgets(
    'clears stale analysis arrows and list immediately after moving',
    (WidgetTester tester) async {
      final client = _FakeAnalysisClient();
      addTearDown(client.close);
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(PikafishApp(analysisClient: client));
      await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
      await tester.pump();
      client.emit(
        _analysisUpdateFromLines([
          ['h2e2', 'h9g7'],
        ]),
      );
      await tester.pump();

      expect(_currentBoard(tester).arrows, isNotEmpty);
      expect(find.textContaining('\u6df1\u5ea6: 12'), findsWidgets);

      await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
      await tester.pump();
      await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
      await tester.pump();

      expect(_currentBoard(tester).arrows, isEmpty);
      expect(find.textContaining('\u6df1\u5ea6: 12'), findsNothing);
      expect(find.text('\u6682\u65e0\u5206\u6790'), findsOneWidget);
    },
  );

  testWidgets('opens the position editor and saves a custom position', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();
    expect(find.text('\u7f16\u8f91\u5c40\u9762'), findsOneWidget);

    await tester.tap(find.text('\u6e05\u7a7a\u68cb\u76d8'));
    await tester.pump();
    expect(
      _currentBoard(tester).position.pieceAt(4, 9),
      const Piece(PieceColor.red, PieceRole.king),
    );
    expect(
      _currentBoard(tester).position.pieceAt(4, 0),
      const Piece(PieceColor.black, PieceRole.king),
    );

    await tester.tap(find.byTooltip('\u7ea2\u5e05'));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 9)));
    await tester.pump();

    await tester.tap(find.byTooltip('\u9ed1\u5c06'));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 0)));
    await tester.pump();

    await tester.tap(find.byTooltip('\u7ea2\u5175'));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 4)));
    await tester.pump();

    await tester.tap(find.text('\u9ed1\u65b9\u8d70'));
    await tester.pump();
    await tester.tap(find.text('\u4fdd\u5b58'));
    await tester.pumpAndSettle();

    final boardView = _currentBoard(tester);
    expect(
      boardView.position.pieceAt(4, 9),
      const Piece(PieceColor.red, PieceRole.king),
    );
    expect(
      boardView.position.pieceAt(4, 0),
      const Piece(PieceColor.black, PieceRole.king),
    );
    expect(
      boardView.position.pieceAt(4, 4),
      const Piece(PieceColor.red, PieceRole.pawn),
    );
    expect(boardView.position.sideToMove.name, 'black');
  });

  testWidgets('keeps the editor open when saving an invalid position', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u6e05\u7a7a\u68cb\u76d8'));
    await tester.pump();
    await tester.tap(find.text('\u4fdd\u5b58'));
    await tester.pump();

    expect(find.text('\u7f16\u8f91\u5c40\u9762'), findsOneWidget);
    expect(
      find.textContaining('\u5c40\u9762\u4e0d\u5408\u6cd5'),
      findsOneWidget,
    );
  });

  testWidgets('pastes fen text into the position editor', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7c98\u8d34\u5c40\u9762'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'position fen 4k4/9/9/9/4p4/9/9/9/9/4K4 b moves e9e8',
    );
    await tester.tap(find.text('\u89e3\u6790'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u4fdd\u5b58'));
    await tester.pumpAndSettle();

    final boardView = _currentBoard(tester);
    expect(
      boardView.position.pieceAt(4, 0),
      const Piece(PieceColor.black, PieceRole.king),
    );
    expect(
      boardView.position.pieceAt(4, 4),
      const Piece(PieceColor.black, PieceRole.pawn),
    );
    expect(
      boardView.position.pieceAt(4, 9),
      const Piece(PieceColor.red, PieceRole.king),
    );
    expect(boardView.position.sideToMove, SideToMove.black);
  });

  testWidgets('keeps the paste dialog open for malformed position text', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u7c98\u8d34\u5c40\u9762'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'not a xiangqi position');
    await tester.tap(find.text('\u89e3\u6790'));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.textContaining('\u65e0\u6cd5\u89e3\u6790\u5c40\u9762'),
      findsOneWidget,
    );
  });

  testWidgets('moves a legal piece by tapping source and target', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    await tester.tapAt(_boardPoint(tester, const BoardSquare(7, 7)));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 7)));
    await tester.pump();

    final boardView = tester.widget<BoardView>(find.byType(BoardView));
    expect(boardView.position.pieceAt(7, 7), isNull);
    expect(
      boardView.position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
    expect(boardView.lastMoveFromSquare, const BoardSquare(7, 7));
    expect(boardView.lastMoveSquare, const BoardSquare(4, 7));
  });

  testWidgets('does not move a legal piece by dragging source to target', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    final from = _boardPoint(tester, const BoardSquare(7, 7));
    final to = _boardPoint(tester, const BoardSquare(4, 7));
    await tester.dragFrom(from, to - from);
    await tester.pump();

    final boardView = tester.widget<BoardView>(find.byType(BoardView));
    expect(
      boardView.position.pieceAt(7, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
    expect(boardView.position.pieceAt(4, 7), isNull);
  });
}

BoardView _currentBoard(WidgetTester tester) {
  return tester.widget<BoardView>(find.byType(BoardView));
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

Rect _boardViewportRect(WidgetTester tester) {
  final wood2Viewport = find.byKey(const ValueKey('wood2_board_visual_zoom'));
  if (wood2Viewport.evaluate().isNotEmpty) {
    return tester.getRect(wood2Viewport);
  }
  return tester.getRect(find.byType(BoardView));
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() condition) async {
  for (var index = 0; index < 100; index += 1) {
    if (condition()) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> _selectLocalEngineWithPonder(WidgetTester tester) async {
  await tester.tap(find.byTooltip('\u8bbe\u7f6e'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('\u8bbe\u7f6e'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('\u5f15\u64ce\u5207\u6362'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('\u672c\u5730\u5f15\u64ce'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const ValueKey('local_engine_ponder')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('local_engine_ponder')));
  await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
  await tester.pumpAndSettle();
}

class _FakeAnalysisClient implements AnalysisClient {
  _FakeAnalysisClient({this.connectError});

  final Object? connectError;
  final _messages = StreamController<ServerMessage>.broadcast();
  final commands = <Map<String, dynamic>>[];
  final connectAttempts = <Uri>[];
  Uri? connectedUri;
  String? connectedAccessKey;

  @override
  Stream<ServerMessage> get messages => _messages.stream;

  @override
  Future<void> connect(Uri uri, {required String accessKey}) async {
    connectAttempts.add(uri);
    final error = connectError;
    if (error != null) {
      throw error;
    }
    connectedUri = uri;
    connectedAccessKey = accessKey;
  }

  @override
  void startAnalysis({required String fen, required int multipv}) {
    commands.add({'type': 'start_analysis', 'fen': fen, 'multipv': multipv});
  }

  @override
  void updatePosition({required String fen}) {
    commands.add({'type': 'update_position', 'fen': fen});
  }

  @override
  void stopAnalysis() {
    commands.add({'type': 'stop_analysis'});
  }

  void emit(ServerMessage message) {
    _messages.add(message);
  }

  @override
  Future<void> close() async {
    if (_messages.isClosed) {
      return;
    }
    await _messages.close();
  }
}

class _FakePonderAnalysisClient extends _FakeAnalysisClient
    implements PonderCapableAnalysisClient {
  @override
  void startPonder({required String fen, required int multipv}) {
    commands.add({'type': 'start_ponder', 'fen': fen, 'multipv': multipv});
  }

  @override
  void ponderHit({required String fen}) {
    commands.add({'type': 'ponderhit', 'fen': fen});
  }

  @override
  void stopPonder() {
    commands.add({'type': 'stop_ponder'});
  }
}

class _FakeCloudOpeningBookRepository extends CloudOpeningBookRepository {
  _FakeCloudOpeningBookRepository(this._candidates)
    : super(
        endpoint: Uri.parse('http://example.test/chessdb.php'),
        timeout: const Duration(seconds: 2),
      );

  final List<OpeningBookCandidate> _candidates;

  @override
  Future<CloudBookQueryResult> queryAll(String fen) async {
    return CloudBookQueryResult.moves(_candidates);
  }

  @override
  Future<CloudBookQueryResult> queryCandidates(
    String fen, {
    required bool includeKnownMoves,
    required bool includeEndgameBook,
  }) async {
    return CloudBookQueryResult.moves(_candidates);
  }
}

void _tapInkWellDirectly(WidgetTester tester, Finder finder) {
  final inkWell = tester.widget<InkWell>(finder);
  inkWell.onTap?.call();
}

class _FakeSoundEffectPlayer implements SoundEffectPlayer {
  var moveCount = 0;
  var captureCount = 0;
  var disposed = false;

  @override
  Future<void> playMove() async {
    moveCount += 1;
  }

  @override
  Future<void> playCapture() async {
    captureCount += 1;
  }

  @override
  void dispose() {
    disposed = true;
  }
}

int _assetImageCount(WidgetTester tester, String assetName) {
  return tester
      .widgetList<Image>(find.byType(Image))
      .where(
        (image) =>
            image.image is AssetImage &&
            (image.image as AssetImage).assetName == assetName,
      )
      .length;
}

AnalysisUpdate _analysisUpdate(
  List<String> pvMoves, {
  String fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
}) {
  return _analysisUpdateFromLines([
    for (final move in pvMoves) [move],
  ], fen: fen);
}

AnalysisUpdate _analysisUpdateFromLines(
  List<List<String>> pvLines, {
  String fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
}) {
  return AnalysisUpdate(
    fen: fen,
    maxDepth: 12,
    elapsedMs: 1000,
    nps: 1200,
    lines: [
      for (var index = 0; index < pvLines.length; index += 1)
        AnalysisLineDto(
          multipv: index + 1,
          depth: 12,
          scoreCp: index == 0 ? 32 : 18,
          pv: pvLines[index],
          pvCn: [
            for (
              var moveIndex = 0;
              moveIndex < pvLines[index].length;
              moveIndex += 1
            )
              '\u70ae\u4e8c\u5e73\u4e94',
          ],
          arrows: const [],
          raw:
              'info depth 12 multipv ${index + 1} pv ${pvLines[index].join(' ')}',
        ),
    ],
  );
}
