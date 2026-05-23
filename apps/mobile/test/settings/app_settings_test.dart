import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  group('AppSettings', () {
    test('uses MVP defaults', () {
      const settings = AppSettings.defaults();

      expect(settings.serverUrl, 'ws://localhost:8787');
      expect(settings.accessKey, isEmpty);
      expect(settings.multipv, 3);
    });

    test('round trips through json', () {
      const settings = AppSettings(
        serverUrl: 'ws://192.168.1.2:8787',
        accessKey: 'secret',
        multipv: 2,
      );

      final decoded = AppSettings.fromJson(settings.toJson());

      expect(decoded.serverUrl, settings.serverUrl);
      expect(decoded.accessKey, settings.accessKey);
      expect(decoded.multipv, settings.multipv);
    });
  });
}
