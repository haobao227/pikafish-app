import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/engine_play/presentation/engine_settings_screen.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  testWidgets('shows engine timing settings and placeholder difficulty types', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: EngineSettingsScreen(initialSettings: AppSettings.defaults()),
      ),
    );

    expect(find.text('\u5206\u6790\u6765\u6e90'), findsOneWidget);
    expect(find.text('\u7ebf\u4e0a\u5f15\u64ce\u8bbe\u7f6e'), findsOneWidget);
    expect(find.text('\u96be\u5ea6\u7c7b\u578b'), findsOneWidget);
    expect(
      find.text('\u6bcf\u6b65\u6700\u957f\u601d\u8003\u65f6\u95f4'),
      findsWidgets,
    );
    await tester.tap(find.byKey(const ValueKey('engine_difficulty_type')));
    await tester.pumpAndSettle();

    expect(find.text('\u56fa\u5b9a \u6b65\u65f6/\u6df1\u5ea6'), findsOneWidget);
    expect(find.text('\u5c40\u65f6(\u5360\u4f4d)'), findsOneWidget);
    expect(find.text('\u5206\u6570\u6b65\u65f6(\u5360\u4f4d)'), findsOneWidget);

    await tester.tap(
      find.text('\u6bcf\u6b65\u6700\u957f\u601d\u8003\u65f6\u95f4').last,
    );
    await tester.pumpAndSettle();

    expect(find.text('\u542f\u7528\u540e\u53f0\u601d\u8003'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(
        '\u4ec5\u5728\u5f00\u5c40\u5e93\u65e0\u62db\u6570\u540e\u624d\u4f7f\u7528\u540e\u53f0\u601d\u8003',
      ),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text(
        '\u4ec5\u5728\u5f00\u5c40\u5e93\u65e0\u62db\u6570\u540e\u624d\u4f7f\u7528\u540e\u53f0\u601d\u8003',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '\u5f15\u64ce\u542f\u52a8\u65f6,\u6700\u957f\u7b49\u5f85\u65f6\u95f4',
      ),
      findsOneWidget,
    );
  });
}
