import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';
import 'package:pikafish_mobile/features/settings/presentation/other_settings_screen.dart';

void main() {
  testWidgets('edits and returns candidate arrow colors', (tester) async {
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
    expect(find.text('\u4e00\u9009\u7bad\u5934\u989c\u8272'), findsOneWidget);
    expect(find.text('\u4e8c\u9009\u7bad\u5934\u989c\u8272'), findsOneWidget);
    expect(find.text('\u4e09\u9009\u7bad\u5934\u989c\u8272'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('arrow_color_1_0xaaef4444')));
    await tester.tap(find.text('\u4fdd\u5b58\u8bbe\u7f6e'));
    await tester.pumpAndSettle();

    expect(saved?.arrowColorValues.first, 0xAAEF4444);
  });
}
