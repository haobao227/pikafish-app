import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/core/protocol/ws_client.dart';
import 'package:pikafish_mobile/features/analysis/presentation/analysis_panel.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/position_state.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/board/presentation/board_painter.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';

void main() {
  testWidgets('shows analysis screen prototype', (WidgetTester tester) async {
    await tester.pumpWidget(const PikafishApp());

    expect(find.text('Pikafish'), findsOneWidget);
    expect(_assetImageCount(tester, 'assets/board/board.png'), 1);
    expect(_assetImageCount(tester, 'assets/pieces/rr.png'), 2);
    expect(find.textContaining('\u6df1\u5ea6'), findsOneWidget);
    expect(find.text('\u6682\u65e0\u5206\u6790'), findsOneWidget);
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

    final boardRect = tester.getRect(find.byType(BoardView));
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
    expect(find.byTooltip('\u7f16\u8f91\u5c40\u9762'), findsOneWidget);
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
    expect(find.text('\u5f00\u5c40\u5e93'), findsOneWidget);
    expect(find.text('\u5bfc\u822a'), findsOneWidget);
    expect(find.text('\u8d8b\u52bf\u56fe'), findsOneWidget);
    expect(find.text('\u7528\u65f6'), findsOneWidget);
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

    final boardRect = tester.getRect(find.byType(BoardView));
    final panelRect = tester.getRect(find.byType(AnalysisPanel));

    expect(tester.takeException(), isNull);
    expect(boardRect.width, lessThanOrEqualTo(320));
    expect(panelRect.top, greaterThan(boardRect.bottom));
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
    expect(find.text('\u5f00\u5c40\u5e93'), findsOneWidget);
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

    expect(tester.takeException(), isNull);
    expect(find.text('\u8bbe\u7f6e'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings_server_url')), findsOneWidget);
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
    await tester.tap(find.byTooltip('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('\u7f16\u8f91\u5c40\u9762'), findsOneWidget);
    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('\u7c98\u8d34\u5c40\u9762'), findsOneWidget);
  });

  testWidgets('uses a larger side-by-side position editor in landscape', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 360));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());
    await tester.tap(find.byTooltip('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();

    final boardRect = tester.getRect(find.byType(BoardView));
    final turnSelectorRect = tester.getRect(
      find.byType(SegmentedButton<SideToMove>),
    );

    expect(tester.takeException(), isNull);
    expect(boardRect.width, greaterThan(220));
    expect(turnSelectorRect.left, greaterThan(boardRect.right));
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

  testWidgets('changes candidate mode to single best move before analysis', (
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
    await tester.tap(find.text('\u5355\u4e00\u6700\u4f73\u62db'));
    await tester.pump();
    await tester.tap(find.text('\u4fdd\u5b58'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(client.commands.single, {
      'type': 'start_analysis',
      'fen': 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      'multipv': 1,
    });
  });

  testWidgets('saves server connection and engine parameters from settings', (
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
    await tester.enterText(
      find.byKey(const ValueKey('settings_server_url')),
      'ws://192.168.1.99:8787',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings_access_key')),
      'server-key',
    );
    await tester.enterText(find.byKey(const ValueKey('settings_threads')), '2');
    await tester.enterText(
      find.byKey(const ValueKey('settings_hash_mb')),
      '128',
    );
    await tester.tap(find.text('\u4fdd\u5b58'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('\u5f00\u59cb\u5206\u6790'));
    await tester.pump();

    expect(client.connectedUri, Uri.parse('ws://192.168.1.99:8787'));
    expect(client.connectedAccessKey, 'server-key');
    expect(client.commands.single['multipv'], 3);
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

  testWidgets('opens the position editor and saves a custom position', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u7f16\u8f91\u5c40\u9762'));
    await tester.pumpAndSettle();
    expect(find.text('\u7f16\u8f91\u5c40\u9762'), findsOneWidget);

    await tester.tap(find.text('\u6e05\u7a7a\u68cb\u76d8'));
    await tester.pump();
    expect(_currentBoard(tester).position.pieceAt(4, 9), isNull);

    await tester.tap(find.byTooltip('\u7ea2\u5e05'));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 9)));
    await tester.pump();

    await tester.tap(find.byTooltip('\u9ed1\u5c06'));
    await tester.pump();
    await tester.tapAt(_boardPoint(tester, const BoardSquare(4, 0)));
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
    expect(boardView.position.sideToMove.name, 'black');
  });

  testWidgets('keeps the editor open when saving an invalid position', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PikafishApp());

    await tester.tap(find.byTooltip('\u7f16\u8f91\u5c40\u9762'));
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

    await tester.tap(find.byTooltip('\u7f16\u8f91\u5c40\u9762'));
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

    await tester.tap(find.byTooltip('\u7f16\u8f91\u5c40\u9762'));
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
  });

  testWidgets('moves a legal piece by dragging source to target', (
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
    expect(boardView.position.pieceAt(7, 7), isNull);
    expect(
      boardView.position.pieceAt(4, 7),
      const Piece(PieceColor.red, PieceRole.cannon),
    );
  });
}

BoardView _currentBoard(WidgetTester tester) {
  return tester.widget<BoardView>(find.byType(BoardView));
}

Offset _boardPoint(WidgetTester tester, BoardSquare square) {
  final boardFinder = find.byType(BoardView);
  final topLeft = tester.getTopLeft(boardFinder);
  final size = tester.getSize(boardFinder);
  final layout = XiangqiBoardLayout.fromSize(size);
  return topLeft + layout.intersection(square.file, square.rank);
}

class _FakeAnalysisClient implements AnalysisClient {
  final _messages = StreamController<ServerMessage>.broadcast();
  final commands = <Map<String, dynamic>>[];
  Uri? connectedUri;
  String? connectedAccessKey;

  @override
  Stream<ServerMessage> get messages => _messages.stream;

  @override
  Future<void> connect(Uri uri, {required String accessKey}) async {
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

  @override
  Future<void> close() async {
    if (_messages.isClosed) {
      return;
    }
    await _messages.close();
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
