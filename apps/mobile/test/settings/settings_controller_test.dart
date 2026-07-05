import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/settings/application/settings_controller.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SettingsController', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('loads settings from local store', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = LocalStore(preferences);
      await store.saveSettings(
        const AppSettings(
          serverUrl: 'ws://server:8787',
          accessKey: 'stored',
          multipv: 2,
          engineThreads: 6,
          engineHashMb: 256,
          analysisSource: AnalysisSource.local,
          localMoveTimeSeconds: 5,
          localMaxDepth: 20,
          localPonder: true,
        ),
      );
      final controller = SettingsController(store);
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.settings.serverUrl, 'ws://server:8787');
      expect(controller.settings.accessKey, 'stored');
      expect(controller.settings.multipv, 2);
      expect(controller.settings.engineThreads, 6);
      expect(controller.settings.engineHashMb, 256);
      expect(controller.settings.analysisSource, AnalysisSource.local);
      expect(controller.settings.localMoveTimeSeconds, 5);
      expect(controller.settings.localMaxDepth, 20);
      expect(controller.settings.localPonder, isTrue);
    });

    test('saves settings and notifies listeners', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = LocalStore(preferences);
      final controller = SettingsController(store);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() {
        notifications += 1;
      });
      const settings = AppSettings(
        serverUrl: 'ws://server:8787',
        accessKey: 'new-key',
        multipv: 1,
        engineThreads: 2,
        engineHashMb: 128,
        analysisSource: AnalysisSource.local,
        localMoveTimeSeconds: 5,
        localMaxDepth: 16,
        localPonder: true,
      );

      await controller.save(settings);

      expect(controller.settings.accessKey, 'new-key');
      expect(store.loadSettings().accessKey, 'new-key');
      expect(store.loadSettings().engineThreads, 2);
      expect(store.loadSettings().engineHashMb, 128);
      expect(store.loadSettings().analysisSource, AnalysisSource.local);
      expect(store.loadSettings().localMoveTimeSeconds, 5);
      expect(store.loadSettings().localMaxDepth, 16);
      expect(store.loadSettings().localPonder, isTrue);
      expect(notifications, 1);
    });
  });
}
