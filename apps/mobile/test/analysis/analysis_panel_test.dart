import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';
import 'package:pikafish_mobile/features/analysis/domain/move_line.dart';
import 'package:pikafish_mobile/features/analysis/presentation/analysis_panel.dart';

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
  testWidgets('shows opening book, navigation, trend, and time tabs', (
    tester,
  ) async {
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
    expect(find.text('\u5f00\u5c40\u5e93'), findsOneWidget);
    expect(find.text('\u5bfc\u822a'), findsOneWidget);
    expect(find.text('\u8d8b\u52bf\u56fe'), findsOneWidget);
    expect(find.text('\u7528\u65f6'), findsOneWidget);

    await tester.tap(find.text('\u5f00\u5c40\u5e93'));
    await tester.pump();
    expect(find.text('\u5f00\u5c40\u5e93\u5019\u9009'), findsOneWidget);
    expect(find.text('\u70ae\u4e8c\u5e73\u4e94'), findsOneWidget);

    await tester.tap(find.text('\u5bfc\u822a'));
    await tester.pump();
    expect(find.text('\u6700\u4f73\u7ebf\u8def'), findsOneWidget);
    expect(find.textContaining('\u9a6c\uff18\u8fdb\uff17'), findsOneWidget);

    await tester.tap(find.text('\u8d8b\u52bf\u56fe'));
    await tester.pump();
    expect(find.text('\u5206\u6570\u8d8b\u52bf'), findsOneWidget);
    expect(find.textContaining('+0.36'), findsOneWidget);

    await tester.tap(find.text('\u7528\u65f6'));
    await tester.pump();
    expect(find.text('\u7528\u65f6\u7edf\u8ba1'), findsOneWidget);
    expect(find.textContaining('301,748,000'), findsOneWidget);
  });

  testWidgets('keeps analysis error visible on advanced tabs', (tester) async {
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.error,
      currentFen:
          'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      depth: 18,
      elapsedMs: 6100,
      nps: 49686000,
      nodes: 301748000,
      lines: [_line()],
      errorText: '\u5f15\u64ce\u8fde\u63a5\u65ad\u5f00',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AnalysisPanel(state: state)),
      ),
    );

    await tester.tap(find.text('\u5f00\u5c40\u5e93'));
    await tester.pump();

    expect(find.text('\u5206\u6790\u9519\u8bef'), findsOneWidget);
    expect(find.text('\u5f15\u64ce\u8fde\u63a5\u65ad\u5f00'), findsOneWidget);
  });

  testWidgets('does not show red opening candidates when black moves', (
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

    await tester.tap(find.text('\u5f00\u5c40\u5e93'));
    await tester.pump();

    expect(
      find.text('\u6682\u65e0\u5f00\u5c40\u5e93\u5339\u914d'),
      findsOneWidget,
    );
    expect(find.text('\u70ae\u4e8c\u5e73\u4e94'), findsNothing);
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
