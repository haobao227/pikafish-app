import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  group('AppSettings', () {
    test('uses MVP defaults', () {
      const settings = AppSettings.defaults();

      expect(settings.serverUrl, 'ws://10.0.2.2:8787');
      expect(settings.accessKey, isEmpty);
      expect(settings.multipv, 3);
      expect(settings.engineThreads, 1);
      expect(settings.engineHashMb, 64);
    });

    test('round trips through json', () {
      const settings = AppSettings(
        serverUrl: 'ws://192.168.1.2:8787',
        accessKey: 'secret',
        multipv: 2,
        engineThreads: 4,
        engineHashMb: 256,
      );

      final decoded = AppSettings.fromJson(settings.toJson());

      expect(decoded.serverUrl, settings.serverUrl);
      expect(decoded.accessKey, settings.accessKey);
      expect(decoded.multipv, settings.multipv);
      expect(decoded.engineThreads, settings.engineThreads);
      expect(decoded.engineHashMb, settings.engineHashMb);
    });

    test('defaults missing json fields for compatibility', () {
      final empty = AppSettings.fromJson({});
      final partial = AppSettings.fromJson({'serverUrl': 'ws://server:8787'});

      expect(empty.serverUrl, 'ws://10.0.2.2:8787');
      expect(empty.accessKey, isEmpty);
      expect(empty.multipv, 3);
      expect(empty.engineThreads, 1);
      expect(empty.engineHashMb, 64);
      expect(partial.serverUrl, 'ws://server:8787');
      expect(partial.accessKey, isEmpty);
      expect(partial.multipv, 3);
      expect(partial.engineThreads, 1);
      expect(partial.engineHashMb, 64);
    });
  });
}
