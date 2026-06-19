import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_manifest.dart';

void main() {
  group('LocalEngineAssetManifest', () {
    test('parses manifest and finds android nnue asset by abi', () {
      final manifest = LocalEngineAssetManifest.fromJson({
        'version': 1,
        'updatedAt': '2026-06-18T12:30:00Z',
        'assets': [
          {
            'id': 'android-arm64-v8a-nnue',
            'type': 'nnue',
            'platform': 'android',
            'abi': 'arm64-v8a',
            'engineVersion': '2026-06-18',
            'fileName': 'pikafish.nnue',
            'sizeBytes': 12345,
            'sha256': 'abc123',
            'downloadUrl': 'https://example.test/pikafish.nnue',
            'minAppVersion': '0.1.0',
            'requiredEntitlement': null,
          },
          {
            'id': 'android-x86_64-engine',
            'type': 'engine',
            'platform': 'android',
            'abi': 'x86_64',
            'engineVersion': '2026-06-18',
            'fileName': 'pikafish',
            'sizeBytes': 456,
            'sha256': 'def456',
            'downloadUrl': 'https://example.test/pikafish',
            'minAppVersion': '0.1.0',
            'requiredEntitlement': 'pro',
          },
        ],
      });

      final asset = manifest.assetForAbi('arm64-v8a');

      expect(manifest.version, 1);
      expect(manifest.updatedAt, DateTime.parse('2026-06-18T12:30:00Z'));
      expect(asset, isNotNull);
      expect(asset!.id, 'android-arm64-v8a-nnue');
      expect(asset.requiredEntitlement, isNull);
      expect(manifest.assetForAbi('x86_64'), isNull);
    });

    test('ignores non-android nnue asset with matching abi', () {
      final manifest = LocalEngineAssetManifest.fromJson({
        'version': 1,
        'updatedAt': '2026-06-18T12:30:00Z',
        'assets': [
          {
            'id': 'ios-arm64-v8a-nnue',
            'type': 'nnue',
            'platform': 'ios',
            'abi': 'arm64-v8a',
            'engineVersion': '2026-06-18',
            'fileName': 'pikafish.nnue',
            'sizeBytes': 12345,
            'sha256': 'abc123',
            'downloadUrl': 'https://example.test/ios/pikafish.nnue',
            'minAppVersion': '0.1.0',
            'requiredEntitlement': null,
          },
        ],
      });

      expect(manifest.assetForAbi('arm64-v8a'), isNull);
    });
  });
}
