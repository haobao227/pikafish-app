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
}
