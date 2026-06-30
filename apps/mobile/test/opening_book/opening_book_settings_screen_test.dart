import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/opening_book/presentation/opening_book_settings_screen.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  testWidgets('shows cloud opening book settings and saves edits', (
    tester,
  ) async {
    AppSettings? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: FilledButton(
                onPressed: () async {
                  saved = await Navigator.of(context).push<AppSettings>(
                    MaterialPageRoute(
                      builder: (context) => const OpeningBookSettingsScreen(
                        initialSettings: AppSettings.defaults(),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('开局库设置'), findsOneWidget);
    expect(find.text('使用云引擎开局库'), findsOneWidget);
    expect(find.text('使用云库'), findsOneWidget);
    expect(find.text('云库地址'), findsOneWidget);
    expect(find.text('超时(秒)'), findsOneWidget);
    expect(find.text('脱谱步数'), findsOneWidget);
    expect(find.text('使用云库常规招法'), findsOneWidget);
    expect(find.text('优先使用云库'), findsNothing);
    expect(find.text('使用云库候选招法'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('opening_book_timeout_seconds')),
      '5',
    );
    await tester.enterText(
      find.byKey(const ValueKey('opening_book_out_of_book_ply_limit')),
      '7',
    );
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(find.text('使用云库残局库'), findsOneWidget);
    await tester.tap(find.text('使用云库残局库'));
    await tester.pump();
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.openingBookSettings.timeoutSeconds, 5);
    expect(saved!.openingBookSettings.outOfBookPlyLimit, 7);
    expect(saved!.openingBookSettings.useEndgameBook, isFalse);
    expect(saved!.openingBookSettings.preferCloudBook, isFalse);
  });
}
