import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/engine_play/presentation/engine_settings_screen.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  testWidgets('online engine switch does not duplicate registration settings', (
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

    expect(find.text('联网注册'), findsNothing);
    expect(find.text('服务器地址'), findsNothing);
    expect(find.text('用户 Key'), findsNothing);
    expect(find.text('校验 Key'), findsNothing);
    expect(find.text('候选招分析'), findsNothing);
    expect(find.text('线上引擎设置'), findsOneWidget);

    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    expect(saved?.analysisSource, AnalysisSource.online);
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
    expect(find.byKey(const ValueKey('local_engine_threads_1')), findsNothing);
    expect(
      find.byKey(const ValueKey('local_engine_threads_6')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('local_engine_threads_8')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('local_engine_hash_mb_16')), findsNothing);
    expect(
      find.byKey(const ValueKey('local_engine_move_time_seconds_1')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('local_engine_move_time_seconds_2')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('local_engine_max_depth_8')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('local_engine_max_depth_12')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('local_engine_threads_2')));
    await tester.tap(find.byKey(const ValueKey('local_engine_hash_mb_32')));
    await tester.tap(
      find.byKey(const ValueKey('local_engine_move_time_seconds_5')),
    );
    await tester.tap(find.byKey(const ValueKey('local_engine_max_depth_20')));
    expect(find.text('候选招数量'), findsNothing);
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
    expect(saved?.multipv, const AppSettings.defaults().multipv);
    expect(saved?.localPonder, isTrue);
  });

  testWidgets('normalizes legacy local engine selections on save', (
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
                    builder: (context) => EngineSettingsScreen(
                      initialSettings: const AppSettings.defaults().copyWith(
                        analysisSource: AnalysisSource.local,
                        engineThreads: 1,
                        engineHashMb: 16,
                        localMoveTimeSeconds: 2,
                        localMaxDepth: 12,
                      ),
                    ),
                  ),
                );
              },
              child: const Text('open legacy'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open legacy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存设置'));
    await tester.pumpAndSettle();

    expect(saved?.analysisSource, AnalysisSource.local);
    expect(saved?.engineThreads, 2);
    expect(saved?.engineHashMb, 32);
    expect(saved?.localMoveTimeSeconds, 5);
    expect(saved?.localMaxDepth, 16);
  });
}
