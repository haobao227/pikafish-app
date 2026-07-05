import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_score.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';
import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';
import 'package:pikafish_mobile/features/analysis/presentation/analysis_panel.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/application/game_record_state.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
import 'package:pikafish_mobile/features/opening_book/data/cloud_opening_book_repository.dart';
import 'package:pikafish_mobile/features/opening_book/domain/opening_book_candidate.dart';

void main() {
  testWidgets('empty analysis state shows placeholders and no null text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AnalysisPanel(state: AnalysisState.initial())),
      ),
    );

    expect(find.text('深度'), findsOneWidget);
    expect(find.text('--'), findsWidgets);
    expect(find.text('暂无分析'), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
  });

  testWidgets('shows analysis error above stale candidate lines', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.error,
      depth: 12,
      elapsedMs: 1200,
      nps: 360000,
      nodes: 432000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 12,
          scoreCp: 28,
          pv: const ['h2e2'],
          pvCn: const ['炮二平五'],
          arrows: const [],
          raw: 'info depth 12 score cp 28 pv h2e2',
        ),
      ],
      errorText: '引擎连接断开',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AnalysisPanel(state: state)),
      ),
    );

    expect(find.text('分析错误'), findsOneWidget);
    expect(find.text('引擎连接断开'), findsOneWidget);
    expect(find.text('炮二平五'), findsOneWidget);
  });

  testWidgets('dismisses analysis error from the banner close button', (
    tester,
  ) async {
    var dismissed = false;
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.error,
      depth: 12,
      elapsedMs: 1200,
      lines: [_line()],
      errorText: '当前用户 Key 没有线上引擎分析权限，请检查 Key 或权限配置',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisPanel(
            state: state,
            onErrorDismissed: () => dismissed = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('关闭分析错误'));

    expect(dismissed, isTrue);
  });

  testWidgets('shows only thinking and navigation tabs', (tester) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      currentFen:
          'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      depth: 18,
      elapsedMs: 6100,
      nps: 49686000,
      nodes: 301748000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 18,
          scoreCp: 36,
          pv: const ['h2e2', 'h9g7'],
          pvCn: const ['\u70ae\u4e8c\u5e73\u4e94', '\u9a6c\uff18\u8fdb\uff17'],
          arrows: const [],
          raw: 'info depth 18 multipv 1 score cp 36 pv h2e2 h9g7',
        ),
      ],
      scoreHistory: const [
        ScoreHistoryPoint(depth: 12, elapsedMs: 3200, scoreCp: 18),
        ScoreHistoryPoint(depth: 18, elapsedMs: 6100, scoreCp: 36),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AnalysisPanel(state: state)),
      ),
    );

    expect(find.text('\u601d\u8003'), findsOneWidget);
    expect(find.text('\u5bfc\u822a'), findsOneWidget);
    expect(find.text('\u5f00\u5c40\u5e93'), findsOneWidget);
    expect(find.text('\u8d8b\u52bf\u56fe'), findsNothing);
    expect(find.text('\u7528\u65f6'), findsNothing);

    await tester.tap(find.text('\u5bfc\u822a'));
    await tester.pump();
    expect(find.text('\u6700\u4f73\u7ebf\u8def'), findsOneWidget);
    expect(find.textContaining('\u9a6c\uff18\u8fdb\uff17'), findsOneWidget);
  });

  testWidgets('shows game record navigation when record state is provided', (
    tester,
  ) async {
    const startFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
    final recordState = GameRecordState(
      tree: GameRecordTree.initial(FenCodec.parse(startFen)).addMove('h2e2'),
      savedRecords: const [],
      historyRecords: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisPanel(
            state: AnalysisState.initial(),
            recordState: recordState,
          ),
        ),
      ),
    );

    await tester.tap(find.text('\u5bfc\u822a'));
    await tester.pump();

    expect(find.text('开始 (0)'), findsOneWidget);
    expect(find.textContaining('炮二平五'), findsOneWidget);
    expect(find.text('\u6700\u4f73\u7ebf\u8def'), findsNothing);
  });

  testWidgets('compact thinking list keeps summary dense and trims move text', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 40,
      elapsedMs: 6100,
      nps: 49686000,
      nodes: 301748000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 40,
          scoreCp: 89,
          pv: const [
            'h2e2',
            'h9g7',
            'b0c2',
            'c6c5',
            'i0h0',
            'i9h9',
            'h0h6',
            'c3c4',
            'b2c2',
          ],
          pvCn: const [
            '\u70ae\u4e8c\u5e73\u4e94',
            '\u9a6c\uff18\u8fdb\uff17',
            '\u9a6c\u4e8c\u8fdb\u4e09',
            '\u5352\uff17\u8fdb\uff11',
            '\u8f66\u4e00\u5e73\u4e8c',
            '\u8f66\uff19\u5e73\uff18',
            '\u8f66\u4e8c\u8fdb\u516d',
            '\u5352\uff13\u8fdb\uff11',
            '\u70ae\u516b\u5e73\u4e03',
          ],
          arrows: const [],
          raw: 'info depth 40 multipv 1 score cp 89 nodes 301748000',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 320,
            child: AnalysisPanel(state: state, compact: true),
          ),
        ),
      ),
    );

    expect(find.textContaining('\u5019\u9009'), findsNothing);
    expect(find.textContaining('\u72b6\u6001'), findsNothing);
    expect(find.byKey(const ValueKey('analysis_move_list')), findsOneWidget);
    expect(find.textContaining('\u6df1\u5ea6: 40'), findsWidgets);
    expect(
      find.text(
        '\u6df1\u5ea6: 40  \u5206\u6570: 89  \u7565\u4f18  6.1\u79d2  nps: 49,686K',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('\u5206\u6570: 89'), findsWidgets);
    expect(find.textContaining('6.1\u79d2'), findsWidgets);
    expect(find.textContaining('nps: 49,686K'), findsOneWidget);
    expect(find.textContaining('info depth'), findsNothing);
    expect(find.text('1'), findsNothing);
    expect(find.textContaining('\u70ae\u4e8c\u5e73\u4e94'), findsOneWidget);
    expect(find.textContaining('\u5352\uff13\u8fdb\uff11'), findsOneWidget);
    expect(find.textContaining('\u70ae\u516b\u5e73\u4e03'), findsNothing);
  });

  testWidgets('black score perspective inverts summary score and judgement', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 24,
      elapsedMs: 5300,
      nps: 3932000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 24,
          scoreCp: 324,
          pv: const ['h2e2'],
          pvCn: const ['炮二平五'],
          arrows: const [],
          raw: 'info depth 24 multipv 1 score cp 324 pv h2e2',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 320,
            child: AnalysisPanel(
              state: state,
              compact: true,
              scorePerspective: AnalysisScorePerspective.black,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('分数: -324  大劣'), findsOneWidget);
    final summaryFinder = find.descendant(
      of: find.byKey(const ValueKey('analysis_log_line_0')),
      matching: find.textContaining('分数: -324  大劣'),
    );
    final summary = tester.widget<Text>(summaryFinder);
    expect(summary.style?.color, const Color(0xFFD11A1A));
  });

  testWidgets('mate scores display as fixed numeric scores', (tester) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 89,
      elapsedMs: 43100,
      nps: 4597000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 89,
          mate: 1,
          pv: const ['h2e2'],
          pvCn: const ['\u5175\u516d\u8fdb\u4e00'],
          arrows: const [],
          raw: 'info depth 89 multipv 1 score mate 1 pv h2e2',
        ),
        MoveLine(
          multipv: 2,
          depth: 88,
          mate: -4,
          pv: const ['h7h6'],
          pvCn: const ['\u5175\u516d\u5e73\u4e03'],
          arrows: const [],
          raw: 'info depth 88 multipv 2 score mate -4 pv h7h6',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 320,
            child: AnalysisPanel(
              state: state,
              compact: true,
              hideThinkingDetails: true,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('Mate'), findsNothing);
    expect(
      find.textContaining('\u5206\u6570: 31999  \u80dc\u52bf'),
      findsWidgets,
    );
    expect(
      find.textContaining('\u5206\u6570: -31999  \u8d25\u52bf'),
      findsOneWidget,
    );

    await tester.tap(find.text('\u5bfc\u822a'));
    await tester.pump();

    expect(find.textContaining('31999  \u6df1 89'), findsOneWidget);
    expect(find.textContaining('Mate'), findsNothing);
  });

  testWidgets('can hide score and thinking move details', (tester) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 40,
      elapsedMs: 9500,
      nps: 63466000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 40,
          scoreCp: -31,
          pv: const ['h2e2', 'h9g7'],
          pvCn: const ['\u70ae\u4e8c\u5e73\u4e94', '\u9a6c\uff18\u8fdb\uff17'],
          arrows: const [],
          raw: 'info depth 40 multipv 1 score cp -31',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisPanel(
            state: state,
            compact: true,
            hideScore: true,
            hideThinkingDetails: true,
          ),
        ),
      ),
    );

    expect(find.textContaining('\u5206\u6570'), findsNothing);
    expect(find.textContaining('\u70ae\u4e8c\u5e73\u4e94'), findsNothing);
    expect(find.textContaining('\u9a6c\uff18\u8fdb\uff17'), findsNothing);
    expect(find.textContaining('\u6df1\u5ea6: 40'), findsWidgets);
    expect(find.textContaining('9.5\u79d2'), findsWidgets);
    expect(find.textContaining('nps: 63,466K'), findsOneWidget);
  });

  testWidgets('uses max thinking move count for candidate move text', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 18,
      elapsedMs: 1400,
      nps: 995000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 18,
          scoreCp: 30,
          pv: const ['a0a1'],
          pvCn: const [
            '\u7b2c\u4e00\u62db',
            '\u7b2c\u4e8c\u62db',
            '\u7b2c\u4e09\u62db',
            '\u7b2c\u56db\u62db',
            '\u7b2c\u4e94\u62db',
          ],
          arrows: const [],
          raw: 'info depth 18 multipv 1 score cp 30',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisPanel(
            state: state,
            compact: true,
            maxThinkingMoveCount: 3,
          ),
        ),
      ),
    );

    expect(find.text('\u7b2c\u4e00\u62db'), findsOneWidget);
    expect(find.text('\u7b2c\u4e09\u62db'), findsOneWidget);
    expect(find.text('\u7b2c\u56db\u62db'), findsNothing);
    expect(find.text('\u7b2c\u4e94\u62db'), findsNothing);
  });

  testWidgets('compact status values follow the current score color', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 20,
      elapsedMs: 2900,
      nps: 940000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 20,
          scoreCp: -20,
          pv: const ['h2e2'],
          pvCn: const ['\u8f669\u5e738'],
          arrows: const [],
          raw: 'info depth 20 score cp -20',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AnalysisPanel(state: state, compact: true)),
      ),
    );

    final metricSpans = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((richText) => richText.text)
        .whereType<TextSpan>()
        .toList();
    expect(metricSpans, isNotEmpty);

    final textSpans = <TextSpan>[];
    void collectTextSpans(TextSpan span) {
      textSpans.add(span);
      for (final child in span.children ?? const <InlineSpan>[]) {
        if (child is TextSpan) {
          collectTextSpans(child);
        }
      }
    }

    for (final metricSpan in metricSpans) {
      collectTextSpans(metricSpan);
    }
    final depthValueSpan = textSpans.singleWhere((span) => span.text == '20');
    final scoreValueSpan = textSpans.singleWhere((span) => span.text == '-20');
    final elapsedValueSpan = textSpans.singleWhere(
      (span) => span.text == '2.9秒',
    );
    expect(depthValueSpan.style?.color, const Color(0xFFD11A1A));
    expect(scoreValueSpan.style?.color, const Color(0xFFD11A1A));
    expect(elapsedValueSpan.style?.color, const Color(0xFFD11A1A));
  });

  testWidgets('negative analysis line summary uses red score color', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 20,
      elapsedMs: 2900,
      nps: 940000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 20,
          scoreCp: -1520,
          pv: const ['h2e2'],
          pvCn: const ['马５进６'],
          arrows: const [],
          raw: 'info depth 20 score cp -1520',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AnalysisPanel(state: state, compact: true)),
      ),
    );

    final summaryFinder = find.descendant(
      of: find.byKey(const ValueKey('analysis_log_line_0')),
      matching: find.text('深度: 20  分数: -1520  败势  2.9秒  nps: 940K'),
    );

    final summary = tester.widget<Text>(summaryFinder);
    expect(summary.style?.color, const Color(0xFFD11A1A));
  });

  testWidgets('compact tabs use black 16sp text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisPanel(state: AnalysisState.initial(), compact: true),
        ),
      ),
    );

    final thinkingText = tester.widget<Text>(find.text('\u601d\u8003'));
    final navigationText = tester.widget<Text>(find.text('\u5bfc\u822a'));

    expect(thinkingText.style?.fontSize, 16);
    expect(navigationText.style?.fontSize, 16);
    expect(thinkingText.style?.color, Colors.black);
    expect(navigationText.style?.color, Colors.black);
  });

  testWidgets('thinking list uses B+ log rows without card borders', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 32,
      elapsedMs: 11600,
      nps: 59212000,
      lines: [
        MoveLine(
          multipv: 1,
          depth: 32,
          scoreCp: 48,
          pv: const [
            'h2e2',
            'h9g7',
            'b0c2',
            'i9h9',
            'i0h0',
            'b9c7',
            'h0h6',
            'c6c5',
            'b2c2',
          ],
          pvCn: const [
            '炮二平五',
            '兵三进一',
            '马２进３',
            '马八进九',
            '车１平２',
            '车九平八',
            '炮８平５',
            '马二进三',
            '炮八平七',
          ],
          arrows: const [],
          raw: 'info depth 32 multipv 1 score cp 48',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 320,
            child: AnalysisPanel(state: state, compact: true),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('analysis_log_line_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('analysis_move_grid_0')), findsOneWidget);
    expect(find.textContaining('深度: 32'), findsWidgets);
    expect(find.text('炮二平五'), findsOneWidget);
    expect(find.text('马二进三'), findsOneWidget);
    expect(find.text('炮八平七'), findsNothing);

    final tile = tester.widget<Container>(
      find.byKey(const ValueKey('analysis_log_line_0')),
    );
    expect((tile.decoration as BoxDecoration?)?.border, isNull);

    final decoratedBoxes = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byKey(const ValueKey('analysis_log_line_0')),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      decoratedBoxes.any((box) {
        final decoration = box.decoration;
        return decoration is BoxDecoration && decoration.borderRadius != null;
      }),
      isFalse,
    );
  });

  testWidgets('compact thinking list scrolls beyond the first three lines', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 34,
      elapsedMs: 72600,
      nps: 1538000,
      nodes: 111000000,
      lines: [
        for (var index = 0; index < 6; index += 1)
          MoveLine(
            multipv: index + 1,
            depth: 34 - index,
            scoreCp: -6 - index,
            pv: ['h2e2'],
            pvCn: ['\u7b2c${index + 1}\u6761\u5019\u9009'],
            arrows: const [],
            raw: 'info depth ${34 - index}',
          ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 360,
            child: AnalysisPanel(state: state, compact: true),
          ),
        ),
      ),
    );

    expect(find.text('\u7b2c1\u6761\u5019\u9009'), findsOneWidget);
    expect(find.text('\u7b2c6\u6761\u5019\u9009'), findsNothing);

    await tester.drag(
      find.byKey(const ValueKey('analysis_move_list')),
      const Offset(0, -260),
    );
    await tester.pump();

    expect(find.text('\u7b2c6\u6761\u5019\u9009'), findsOneWidget);
  });

  testWidgets('compact thinking list fits three full candidate rows', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      depth: 33,
      elapsedMs: 79100,
      nps: 887000,
      lines: [
        for (var index = 0; index < 3; index += 1)
          MoveLine(
            multipv: index + 1,
            depth: 33 - index,
            scoreCp: 25 - index,
            pv: const [
              'h2e2',
              'h9g7',
              'b0c2',
              'c6c5',
              'i0h0',
              'i9h9',
              'h0h6',
              'c3c4',
            ],
            pvCn: [
              '\u70ae\u516b\u5e73\u4e94',
              '\u9a6c2\u8fdb3',
              '\u5175\u4e03\u8fdb\u4e00',
              '\u8f661\u5e732',
              '\u9a6c\u516b\u8fdb\u4e03',
              '\u53527\u8fdb1',
              '\u8f66\u4e5d\u5e73\u516b',
              '\u9a6c8\u8fdb7',
            ],
            arrows: const [],
            raw: 'info depth ${33 - index}',
          ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 360,
            child: AnalysisPanel(state: state, compact: true),
          ),
        ),
      ),
    );

    final listRect = tester.getRect(
      find.byKey(const ValueKey('analysis_move_list')),
    );
    final thirdRect = tester.getRect(
      find.byKey(const ValueKey('analysis_log_line_2')),
    );
    final firstRect = tester.getRect(
      find.byKey(const ValueKey('analysis_log_line_0')),
    );

    expect(thirdRect.bottom, lessThanOrEqualTo(listRect.bottom));
    expect(firstRect.height, greaterThanOrEqualTo(66));
  });

  testWidgets('exposes opening book tab for cloud book candidates', (
    tester,
  ) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      currentFen:
          'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR b',
      depth: 18,
      elapsedMs: 6100,
      nps: 49686000,
      nodes: 301748000,
      lines: [_line()],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AnalysisPanel(state: state)),
      ),
    );

    expect(find.text('\u5f00\u5c40\u5e93'), findsOneWidget);
    expect(find.text('\u70ae\u4e8c\u5e73\u4e94'), findsOneWidget);
  });

  testWidgets('passes current record ply to opening book tab', (tester) async {
    const startFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
    final tree = GameRecordTree.initial(FenCodec.parse(startFen))
        .addMove('h2e2')
        .addMove('h9g7')
        .addMove('b0c2')
        .addMove('c6c5')
        .addMove('a0a1');
    final repository = _RecordingCloudOpeningBookRepository();
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      currentFen: tree.currentNode.afterFen,
      lines: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisPanel(
            state: state,
            recordState: GameRecordState(
              tree: tree,
              savedRecords: const [],
              historyRecords: const [],
            ),
            openingBookRepository: repository,
          ),
        ),
      ),
    );

    await tester.tap(find.text('\u5f00\u5c40\u5e93'));
    await tester.pumpAndSettle();

    expect(repository.requests.single.includeKnownMoves, isFalse);
    expect(repository.requests.single.includeEndgameBook, isTrue);
  });
}

MoveLine _line() {
  return MoveLine(
    multipv: 1,
    depth: 18,
    scoreCp: 36,
    pv: const ['h2e2', 'h9g7'],
    pvCn: const ['\u70ae\u4e8c\u5e73\u4e94', '\u9a6c\uff18\u8fdb\uff17'],
    arrows: const [],
    raw: 'info depth 18 multipv 1 score cp 36 pv h2e2 h9g7',
  );
}

class _RecordingCloudOpeningBookRepository extends CloudOpeningBookRepository {
  _RecordingCloudOpeningBookRepository()
    : super(
        endpoint: Uri.parse('http://example.test/chessdb.php'),
        timeout: const Duration(seconds: 2),
      );

  final requests = <({bool includeKnownMoves, bool includeEndgameBook})>[];

  @override
  Future<CloudBookQueryResult> queryCandidates(
    String fen, {
    required bool includeKnownMoves,
    required bool includeEndgameBook,
  }) async {
    requests.add((
      includeKnownMoves: includeKnownMoves,
      includeEndgameBook: includeEndgameBook,
    ));
    return const CloudBookQueryResult.status(CloudBookResultKind.noBestMove);
  }
}
