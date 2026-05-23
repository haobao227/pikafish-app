import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';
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
}
