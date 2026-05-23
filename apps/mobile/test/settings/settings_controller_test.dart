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
        ),
      );
      final controller = SettingsController(store);
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.settings.serverUrl, 'ws://server:8787');
      expect(controller.settings.accessKey, 'stored');
      expect(controller.settings.multipv, 2);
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
      );

      await controller.save(settings);

      expect(controller.settings.accessKey, 'new-key');
      expect(store.loadSettings().accessKey, 'new-key');
      expect(notifications, 1);
    });
  });
}
