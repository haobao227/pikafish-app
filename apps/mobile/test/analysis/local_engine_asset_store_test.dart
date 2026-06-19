import 'dart:io';
import 'dart:ffi';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_store.dart';

void main() {
  group('localEngineAbiDirectory', () {
    test('maps supported Android ABIs to resource directories', () {
      expect(
        localEngineAbiDirectory(abi: Abi.androidArm64),
        'android-arm64-v8a',
      );
      expect(localEngineAbiDirectory(abi: Abi.androidX64), 'android-x86_64');
    });

    test('throws readable exception for unsupported ABIs', () {
      expect(
        () => localEngineAbiDirectory(abi: Abi.linuxX64),
        throwsA(isA<LocalEngineAssetStoreException>()),
      );
    });
  });

  group('LocalEngineAssetStore', () {
    test(
      'reports missing, reads ready metadata, and deletes resource files',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp(
          'pikafish-engine-asset-store-test-',
        );
        addTearDown(() => tempRoot.delete(recursive: true));
        final store = LocalEngineAssetStore(
          rootDirectoryProvider: () async => tempRoot,
        );

        final missing = await store.readState(
          abiDirectory: 'android-arm64-v8a',
        );

        expect(missing.kind, LocalEngineAssetStateKind.missing);
        expect(missing.nnuePath, isNull);
        expect(missing.metadata, isNull);

        final metadata = LocalEngineResourceMetadata(
          assetId: 'android-arm64-v8a-nnue',
          engineVersion: '2026-06-18',
          sizeBytes: 3,
          sha256:
              '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
          downloadedAt: DateTime.parse('2026-06-18T12:30:00Z'),
        );
        await store.saveResourceMetadata(
          abiDirectory: 'android-arm64-v8a',
          metadata: metadata,
        );
        final nnue = await store.nnueFile(abiDirectory: 'android-arm64-v8a');
        await nnue.writeAsBytes(const [1, 2, 3]);

        final ready = await store.readState(abiDirectory: 'android-arm64-v8a');

        expect(ready.kind, LocalEngineAssetStateKind.ready);
        expect(ready.nnuePath, nnue.path);
        expect(ready.metadata!.assetId, metadata.assetId);
        expect(ready.metadata!.downloadedAt, metadata.downloadedAt);

        final temporaryDownload = await store.temporaryDownloadFile(
          abiDirectory: 'android-arm64-v8a',
        );
        await temporaryDownload.writeAsBytes(const [4, 5, 6]);

        await store.deleteLocalResource(abiDirectory: 'android-arm64-v8a');

        expect(await nnue.exists(), isFalse);
        expect(
          await (await store.metadataFile(
            abiDirectory: 'android-arm64-v8a',
          )).exists(),
          isFalse,
        );
        expect(await temporaryDownload.exists(), isFalse);
      },
    );

    test('reports metadataMissing when nnue exists without metadata', () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'pikafish-engine-asset-store-test-',
      );
      addTearDown(() => tempRoot.delete(recursive: true));
      final store = LocalEngineAssetStore(
        rootDirectoryProvider: () async => tempRoot,
      );
      final nnue = await store.nnueFile(abiDirectory: 'android-arm64-v8a');
      await nnue.parent.create(recursive: true);
      await nnue.writeAsBytes(const [1, 2, 3]);

      final state = await store.readState(abiDirectory: 'android-arm64-v8a');

      expect(state.kind, LocalEngineAssetStateKind.metadataMissing);
      expect(state.nnuePath, nnue.path);
      expect(state.metadata, isNull);
    });

    test(
      'reports metadataMissing when metadata json cannot be parsed',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp(
          'pikafish-engine-asset-store-test-',
        );
        addTearDown(() => tempRoot.delete(recursive: true));
        final store = LocalEngineAssetStore(
          rootDirectoryProvider: () async => tempRoot,
        );
        final nnue = await store.nnueFile(abiDirectory: 'android-arm64-v8a');
        await nnue.parent.create(recursive: true);
        await nnue.writeAsBytes(const [1, 2, 3]);
        final metadata = await store.metadataFile(
          abiDirectory: 'android-arm64-v8a',
        );
        await metadata.writeAsString('{not valid json');

        final state = await store.readState(abiDirectory: 'android-arm64-v8a');

        expect(state.kind, LocalEngineAssetStateKind.metadataMissing);
        expect(state.nnuePath, nnue.path);
        expect(state.metadata, isNull);
      },
    );

    test(
      'reports metadataMissing when metadata fields are incomplete',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp(
          'pikafish-engine-asset-store-test-',
        );
        addTearDown(() => tempRoot.delete(recursive: true));
        final store = LocalEngineAssetStore(
          rootDirectoryProvider: () async => tempRoot,
        );
        final nnue = await store.nnueFile(abiDirectory: 'android-arm64-v8a');
        await nnue.parent.create(recursive: true);
        await nnue.writeAsBytes(const [1, 2, 3]);
        final metadata = await store.metadataFile(
          abiDirectory: 'android-arm64-v8a',
        );
        await metadata.writeAsString('{"assetId":"android-arm64-v8a-nnue"}');

        final state = await store.readState(abiDirectory: 'android-arm64-v8a');

        expect(state.kind, LocalEngineAssetStateKind.metadataMissing);
        expect(state.nnuePath, nnue.path);
        expect(state.metadata, isNull);
      },
    );

    test('reports integrityFailed when nnue does not match metadata', () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'pikafish-engine-asset-store-test-',
      );
      addTearDown(() => tempRoot.delete(recursive: true));
      final store = LocalEngineAssetStore(
        rootDirectoryProvider: () async => tempRoot,
      );
      final nnue = await store.nnueFile(abiDirectory: 'android-arm64-v8a');
      await nnue.parent.create(recursive: true);
      await nnue.writeAsBytes(const [4, 5, 6]);
      await store.saveResourceMetadata(
        abiDirectory: 'android-arm64-v8a',
        metadata: LocalEngineResourceMetadata(
          assetId: 'android-arm64-v8a-nnue',
          engineVersion: '2026-06-18',
          sizeBytes: 3,
          sha256:
              '039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81',
          downloadedAt: DateTime.parse('2026-06-18T12:30:00Z'),
        ),
      );

      final state = await store.readState(abiDirectory: 'android-arm64-v8a');

      expect(state.kind, LocalEngineAssetStateKind.integrityFailed);
      expect(state.nnuePath, nnue.path);
      expect(state.message, contains('SHA256'));
    });
  });
}
