import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/presentation/analysis_toolbar.dart';

void main() {
  testWidgets('toolbar menu hides legacy entries and keeps core entries', (
    tester,
  ) async {
    final actions = <AnalysisToolbarMenuAction>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisToolbar(
            analysisEnabled: false,
            isConnecting: false,
            canGoBack: false,
            canGoForward: false,
            boardFlipped: false,
            boardThemeId: 'default',
            enginePlaySide: null,
            backgroundThinkingActive: false,
            onMenuAction: actions.add,
            onBoardThemeSelected: (_) {},
            onResetPosition: () {},
            onEnginePlaySideChanged: (_) {},
            onToggleAnalysis: () {},
            onPrevious: () {},
            onNext: () {},
            onQuickMove: () {},
            onVariationMove: () {},
            onToggleBoardSide: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('toolbar_menu')));
    await tester.pumpAndSettle();

    expect(find.text('连接'), findsNothing);
    expect(find.text('浏览本局'), findsNothing);
    expect(find.text('Language'), findsNothing);
    expect(find.text('学校'), findsNothing);
    expect(find.text('连接诊断'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('局面 & 棋谱'), findsOneWidget);
    expect(find.text('检查更新'), findsOneWidget);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    expect(actions, contains(AnalysisToolbarMenuAction.settingsMenu));

    await tester.tap(find.byKey(const ValueKey('toolbar_menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();

    expect(actions, contains(AnalysisToolbarMenuAction.checkUpdates));
  });
}
