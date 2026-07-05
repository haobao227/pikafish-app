import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';
import 'package:pikafish_mobile/features/settings/presentation/analysis_settings_screen.dart';

void main() {
  testWidgets('debug registration settings show editable server url', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AnalysisSettingsScreen(
          initialSettings: AppSettings.defaults(),
          showServerUrlField: true,
        ),
      ),
    );

    expect(find.byKey(const ValueKey('settings_server_url')), findsOneWidget);
    expect(find.text('\u670d\u52a1\u5668\u5730\u5740'), findsOneWidget);
  });

  testWidgets(
    'production registration settings hide server url and save online url',
    (tester) async {
      AppSettings? saved;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () async {
                  saved = await Navigator.of(context).push<AppSettings>(
                    MaterialPageRoute(
                      builder: (context) => const AnalysisSettingsScreen(
                        initialSettings: AppSettings(
                          serverUrl: defaultDebugServerUrl,
                          accessKey: '',
                          multipv: 3,
                          engineThreads: 1,
                          engineHashMb: 64,
                        ),
                        showServerUrlField: false,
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

      expect(find.byKey(const ValueKey('settings_server_url')), findsNothing);
      expect(find.text('\u670d\u52a1\u5668\u5730\u5740'), findsNothing);
      expect(find.byKey(const ValueKey('settings_access_key')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings_threads')), findsNothing);
      expect(find.byKey(const ValueKey('settings_hash_mb')), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('settings_access_key')),
        'user-key',
      );
      await tester.tap(find.text('\u4fdd\u5b58'));
      await tester.pumpAndSettle();

      expect(saved?.serverUrl, defaultOnlineServerUrl);
      expect(saved?.accessKey, 'user-key');
      expect(saved?.multipv, 3);
      expect(saved?.engineThreads, 1);
      expect(saved?.engineHashMb, 64);
    },
  );

  testWidgets(
    'registration fixes multipv and preserves local engine settings',
    (tester) async {
      AppSettings? saved;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () async {
                  saved = await Navigator.of(context).push<AppSettings>(
                    MaterialPageRoute(
                      builder: (context) => const AnalysisSettingsScreen(
                        initialSettings: AppSettings(
                          serverUrl: 'ws://10.0.2.2:8787',
                          accessKey: 'old-key',
                          multipv: 1,
                          engineThreads: 4,
                          engineHashMb: 128,
                        ),
                        showServerUrlField: true,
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

      expect(find.byKey(const ValueKey('settings_threads')), findsNothing);
      expect(find.byKey(const ValueKey('settings_hash_mb')), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('settings_access_key')),
        'new-key',
      );
      await tester.tap(find.text('\u4fdd\u5b58'));
      await tester.pumpAndSettle();

      expect(saved?.accessKey, 'new-key');
      expect(saved?.multipv, 3);
      expect(saved?.engineThreads, 4);
      expect(saved?.engineHashMb, 128);
    },
  );
}
