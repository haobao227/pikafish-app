import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';
import 'package:pikafish_mobile/features/settings/presentation/other_settings_screen.dart';

void main() {
  testWidgets('edits other analysis display settings and arrow colors', (
    tester,
  ) async {
    AppSettings? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () async {
                saved = await Navigator.of(context).push<AppSettings>(
                  MaterialPageRoute(
                    builder: (context) => const OtherSettingsScreen(
                      initialSettings: AppSettings.defaults(),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('\u5176\u4ed6\u8bbe\u7f6e'), findsOneWidget);
    expect(find.text('\u5019\u9009\u62db\u6570\u91cf'), findsNothing);
    expect(find.text('\u6700\u5927\u601d\u8003\u7ec6\u8282'), findsOneWidget);
    expect(find.text('\u5f00\u542f\u97f3\u6548'), findsOneWidget);
    expect(
      find.text(
        '\u7a0b\u5e8f\u542f\u52a8\u540e\uff0c\u81ea\u52a8\u6062\u590d\u4e0a\u6b21\u5c40\u9762',
      ),
      findsOneWidget,
    );
    expect(find.text('\u663e\u793a\u68cb\u6b65\u63d0\u793a'), findsOneWidget);
    expect(find.text('\u9690\u85cf\u5206\u6570'), findsOneWidget);
    expect(find.text('\u9690\u85cf\u601d\u8003\u7ec6\u8282'), findsOneWidget);
    expect(
      find.text('\u6700\u5927\u601d\u8003\u7ec6\u8282\u663e\u793a\u62db\u6cd5'),
      findsOneWidget,
    );
    expect(find.text('\u5df1\u65b9\u7bad\u5934\u989c\u8272'), findsOneWidget);
    expect(find.text('\u5bf9\u65b9\u7bad\u5934\u989c\u8272'), findsOneWidget);
    expect(find.text('\u4e00\u9009\u7bad\u5934\u989c\u8272'), findsNothing);
    expect(find.text('\u4e09\u9009\u7bad\u5934\u989c\u8272'), findsNothing);

    await _tapVisible(
      tester,
      find.byKey(const ValueKey('settings_sound_enabled')),
    );
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('settings_restore_last_position')),
    );
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('settings_hide_score')),
    );
    await _tapVisible(
      tester,
      find.byKey(const ValueKey('settings_hide_thinking_details')),
    );

    await _tapVisible(
      tester,
      find.byKey(const ValueKey('max_thinking_details_dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('6').last);
    await tester.pumpAndSettle();

    await _tapVisible(
      tester,
      find.byKey(const ValueKey('move_hint_display_dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('\u5206\u6790\u6a21\u5f0f\u65f6\u663e\u793a').last,
    );
    await tester.pumpAndSettle();

    await _enterVisible(
      tester,
      find.byKey(const ValueKey('max_thinking_move_count_field')),
      '16',
    );
    _tapInkWellDirectly(
      tester,
      find.byKey(const ValueKey('own_arrow_color_0xffef4444')),
    );
    _tapInkWellDirectly(
      tester,
      find.byKey(const ValueKey('opponent_arrow_color_0xff1d4ed8')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(saved?.multipv, 6);
    expect(saved?.soundEffectsEnabled, isTrue);
    expect(saved?.restoreLastPositionOnStartup, isFalse);
    expect(saved?.moveHintDisplayMode, MoveHintDisplayMode.analysisOnly);
    expect(saved?.hideScore, isTrue);
    expect(saved?.hideThinkingDetails, isTrue);
    expect(saved?.maxThinkingMoveCount, 16);
    expect(saved?.arrowColorValues, const [0xFFEF4444, 0xFF1D4ED8]);
  });

  testWidgets('rejects move count outside one through sixteen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OtherSettingsScreen(initialSettings: AppSettings.defaults()),
      ),
    );

    await _enterVisible(
      tester,
      find.byKey(const ValueKey('max_thinking_move_count_field')),
      '17',
    );
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pump();

    expect(
      find.text('\u8bf7\u8f93\u5165 1-16 \u4e4b\u95f4\u7684\u6574\u6570'),
      findsOneWidget,
    );
  });
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.35,
    duration: Duration.zero,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enterVisible(
  WidgetTester tester,
  Finder finder,
  String text,
) async {
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.35,
    duration: Duration.zero,
  );
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
}

void _tapInkWellDirectly(WidgetTester tester, Finder finder) {
  final inkWell = tester.widget<InkWell>(finder);
  inkWell.onTap?.call();
}
