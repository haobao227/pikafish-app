import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('LocalStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('returns default settings before anything is saved', () async {
      final store = LocalStore(await SharedPreferences.getInstance());

      final settings = store.loadSettings();

      expect(settings.serverUrl, 'ws://10.0.2.2:8787');
      expect(settings.accessKey, isEmpty);
      expect(settings.multipv, 3);
      expect(settings.engineThreads, 4);
      expect(settings.engineHashMb, 64);
      expect(settings.analysisSource, AnalysisSource.online);
      expect(settings.localMoveTimeSeconds, 5);
      expect(settings.localMaxDepth, 16);
      expect(settings.localPonder, isFalse);
    });

    test('persists settings as json', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = LocalStore(preferences);
      const settings = AppSettings(
        serverUrl: 'ws://10.0.0.5:8787',
        accessKey: 'key',
        multipv: 1,
        engineThreads: 2,
        engineHashMb: 128,
        analysisSource: AnalysisSource.local,
        localMoveTimeSeconds: 5,
        localMaxDepth: 20,
        localPonder: true,
      );

      await store.saveSettings(settings);

      final reloaded = LocalStore(preferences).loadSettings();
      expect(reloaded.serverUrl, settings.serverUrl);
      expect(reloaded.accessKey, settings.accessKey);
      expect(reloaded.multipv, settings.multipv);
      expect(reloaded.engineThreads, settings.engineThreads);
      expect(reloaded.engineHashMb, settings.engineHashMb);
      expect(reloaded.analysisSource, settings.analysisSource);
      expect(reloaded.localMoveTimeSeconds, settings.localMoveTimeSeconds);
      expect(reloaded.localMaxDepth, settings.localMaxDepth);
      expect(reloaded.localPonder, settings.localPonder);
    });

    test('persists positions as a string list', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = LocalStore(preferences);
      const positions = ['fen a', 'fen b'];

      await store.savePositionFens(positions);

      expect(LocalStore(preferences).loadPositionFens(), positions);
    });

    test('persists the last active position fen', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = LocalStore(preferences);

      expect(store.loadLastPositionFen(), isNull);

      await store.saveLastPositionFen('last fen');
      expect(LocalStore(preferences).loadLastPositionFen(), 'last fen');
    });
  });
}
