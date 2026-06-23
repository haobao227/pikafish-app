import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/engine_play/presentation/engine_settings_screen.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  testWidgets('saves online engine registration and candidate settings', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    AppSettings? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () async {
                saved = await Navigator.of(context).push<AppSettings>(
                  MaterialPageRoute(
                    builder: (context) => const EngineSettingsScreen(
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

    expect(find.text('联网注册'), findsOneWidget);
    expect(find.text('服务器地址'), findsOneWidget);
    expect(find.text('用户 Key'), findsOneWidget);
    expect(find.text('校验 Key'), findsOneWidget);
    expect(find.text('候选招分析'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('engine_access_key')),
      'pk_live_test',
    );
    await tester.tap(find.byKey(const ValueKey('online_engine_multipv_1')));
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    expect(saved?.analysisSource, AnalysisSource.online);
    expect(saved?.multipv, 1);
  });

  testWidgets('saves local engine source and performance settings', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    AppSettings? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () async {
                saved = await Navigator.of(context).push<AppSettings>(
                  MaterialPageRoute(
                    builder: (context) => const EngineSettingsScreen(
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

    expect(find.text('引擎切换'), findsOneWidget);
    expect(find.text('分析来源'), findsOneWidget);

    await tester.tap(find.text('本地引擎'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('local_engine_threads_2')));
    await tester.tap(find.byKey(const ValueKey('local_engine_hash_mb_32')));
    await tester.tap(
      find.byKey(const ValueKey('local_engine_move_time_seconds_5')),
    );
    await tester.tap(find.byKey(const ValueKey('local_engine_max_depth_20')));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('engine_multipv_1')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('engine_multipv_1')));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('local_engine_ponder')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('local_engine_ponder')));
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    expect(saved?.analysisSource, AnalysisSource.local);
    expect(saved?.engineThreads, 2);
    expect(saved?.engineHashMb, 32);
    expect(saved?.localMoveTimeSeconds, 5);
    expect(saved?.localMaxDepth, 20);
    expect(saved?.multipv, 1);
    expect(saved?.localPonder, isTrue);
  });
}
