import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_downloader.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_store.dart';

void main() {
  group('LocalEngineAssetDownloader', () {
    test('downloads matching abi asset and saves verified resource', () async {
      final fixture = await _DownloaderFixture.start(
        assetSha256: sha256.convert(const [1, 2, 3]).toString(),
        downloadBytes: const [1, 2, 3],
      );
      addTearDown(fixture.dispose);
      final temporaryDownload = await fixture.store.temporaryDownloadFile(
        abiDirectory: 'android-arm64-v8a',
      );
      await temporaryDownload.parent.create(recursive: true);
      await temporaryDownload.writeAsBytes(const [9, 9, 9]);

      final metadata = await fixture.downloader.downloadForAbi(
        abiDirectory: 'android-arm64-v8a',
      );

      final state = await fixture.store.readState(
        abiDirectory: 'android-arm64-v8a',
      );
      final nnue = await fixture.store.nnueFile(
        abiDirectory: 'android-arm64-v8a',
      );
      expect(await temporaryDownload.exists(), isFalse);
      expect(state.kind, LocalEngineAssetStateKind.ready);
      expect(await nnue.readAsBytes(), const [1, 2, 3]);
      expect(metadata.assetId, 'android-arm64-v8a-nnue');
      expect(state.metadata!.assetId, 'android-arm64-v8a-nnue');
      expect(fixture.seenAccessKeys, everyElement('secret-key'));
    });

    test('keeps old nnue and deletes temp when checksum fails', () async {
      final fixture = await _DownloaderFixture.start(
        assetSha256: ''.padLeft(64, '0'),
        downloadBytes: const [1, 2, 3],
      );
      addTearDown(fixture.dispose);
      final nnue = await fixture.store.nnueFile(
        abiDirectory: 'android-arm64-v8a',
      );
      await nnue.parent.create(recursive: true);
      await nnue.writeAsBytes(const [7, 7, 7]);

      await expectLater(
        fixture.downloader.downloadForAbi(abiDirectory: 'android-arm64-v8a'),
        throwsA(isA<LocalEngineAssetDownloadException>()),
      );

      final temporaryDownload = await fixture.store.temporaryDownloadFile(
        abiDirectory: 'android-arm64-v8a',
      );
      expect(await nnue.readAsBytes(), const [7, 7, 7]);
      expect(await temporaryDownload.exists(), isFalse);
    });

    test('reports download progress percentage', () async {
      final fixture = await _DownloaderFixture.start(
        assetSha256: sha256
            .convert(List<int>.generate(10, (index) => index))
            .toString(),
        downloadBytes: List<int>.generate(10, (index) => index),
      );
      addTearDown(fixture.dispose);
      final progress = <int>[];

      await fixture.downloader.downloadForAbi(
        abiDirectory: 'android-arm64-v8a',
        onDownloadProgress: progress.add,
      );

      expect(progress.first, 0);
      expect(progress.last, 100);
      expect(progress, contains(100));
    });

    test(
      'restores old nnue when metadata save fails after replacement',
      () async {
        final fixture = await _DownloaderFixture.start(
          assetSha256: sha256.convert(const [1, 2, 3]).toString(),
          downloadBytes: const [1, 2, 3],
          storeFactory: (root) =>
              _FailingMetadataStore(rootDirectoryProvider: () async => root),
        );
        addTearDown(fixture.dispose);
        final nnue = await fixture.store.nnueFile(
          abiDirectory: 'android-arm64-v8a',
        );
        await nnue.parent.create(recursive: true);
        await nnue.writeAsBytes(const [7, 7, 7]);

        await expectLater(
          fixture.downloader.downloadForAbi(abiDirectory: 'android-arm64-v8a'),
          throwsA(isA<StateError>()),
        );

        expect(await nnue.readAsBytes(), const [7, 7, 7]);
        expect(await File('${nnue.path}.backup').exists(), isFalse);
      },
    );

    test('throws asset_missing when manifest has no abi match', () async {
      final fixture = await _DownloaderFixture.start(
        assetSha256: sha256.convert(const [1, 2, 3]).toString(),
        downloadBytes: const [1, 2, 3],
        assetAbi: 'x86_64',
      );
      addTearDown(fixture.dispose);

      await expectLater(
        fixture.downloader.downloadForAbi(abiDirectory: 'android-arm64-v8a'),
        throwsA(
          isA<LocalEngineAssetDownloadException>().having(
            (error) => error.code,
            'code',
            'asset_missing',
          ),
        ),
      );
    });

    test('rejects cross-origin absolute download urls', () async {
      final fixture = await _DownloaderFixture.start(
        assetSha256: sha256.convert(const [1, 2, 3]).toString(),
        downloadBytes: const [1, 2, 3],
        downloadUrl: 'https://evil.example/pikafish.nnue',
      );
      addTearDown(fixture.dispose);

      await expectLater(
        fixture.downloader.downloadForAbi(abiDirectory: 'android-arm64-v8a'),
        throwsA(
          isA<LocalEngineAssetDownloadException>().having(
            (error) => error.code,
            'code',
            'download_url_not_allowed',
          ),
        ),
      );

      expect(fixture.requestedPaths, ['/api/engine-assets/manifest']);
    });

    test('maps ws server base uri to http api requests', () async {
      final fixture = await _DownloaderFixture.start(
        assetSha256: sha256.convert(const [1, 2, 3]).toString(),
        downloadBytes: const [1, 2, 3],
        useWebSocketBaseUri: true,
      );
      addTearDown(fixture.dispose);

      await fixture.downloader.downloadForAbi(
        abiDirectory: 'android-arm64-v8a',
      );

      expect(fixture.requestedPaths, contains('/api/engine-assets/manifest'));
      expect(fixture.requestedPaths, contains('/api/engine-assets/nnue'));
    });
  });
}

class _DownloaderFixture {
  const _DownloaderFixture({
    required this.server,
    required this.root,
    required this.store,
    required this.downloader,
    required this.seenAccessKeys,
    required this.requestedPaths,
  });

  static Future<_DownloaderFixture> start({
    required String assetSha256,
    required List<int> downloadBytes,
    String assetAbi = 'arm64-v8a',
    bool useWebSocketBaseUri = false,
    String downloadUrl = '/api/engine-assets/nnue',
    LocalEngineAssetStore Function(Directory root)? storeFactory,
  }) async {
    final root = await Directory.systemTemp.createTemp(
      'pikafish-engine-asset-downloader-test-',
    );
    final store =
        storeFactory?.call(root) ??
        LocalEngineAssetStore(rootDirectoryProvider: () async => root);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final seenAccessKeys = <String?>[];
    final requestedPaths = <String>[];
    unawaited(
      server.forEach((request) async {
        seenAccessKeys.add(request.headers.value('x-access-key'));
        requestedPaths.add(request.uri.path);
        if (request.uri.path == '/api/engine-assets/manifest') {
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'ok': true,
              'manifest': {
                'version': 1,
                'updatedAt': '2026-06-18T12:30:00Z',
                'assets': [
                  {
                    'id': 'android-$assetAbi-nnue',
                    'type': 'nnue',
                    'platform': 'android',
                    'abi': assetAbi,
                    'engineVersion': '2026-06-18',
                    'fileName': 'pikafish.nnue',
                    'sizeBytes': downloadBytes.length,
                    'sha256': assetSha256,
                    'downloadUrl': downloadUrl,
                    'minAppVersion': '0.1.0',
                    'requiredEntitlement': null,
                  },
                ],
              },
            }),
          );
        } else if (request.uri.path == '/api/engine-assets/nnue') {
          request.response.add(downloadBytes);
        } else {
          request.response.statusCode = HttpStatus.notFound;
        }
        await request.response.close();
      }),
    );
    final scheme = useWebSocketBaseUri ? 'ws' : 'http';
    final downloader = LocalEngineAssetDownloader(
      serverBaseUri: Uri.parse(
        '$scheme://${server.address.host}:${server.port}/ws?ignored=true',
      ),
      accessKey: ' secret-key ',
      store: store,
    );
    return _DownloaderFixture(
      server: server,
      root: root,
      store: store,
      downloader: downloader,
      seenAccessKeys: seenAccessKeys,
      requestedPaths: requestedPaths,
    );
  }

  final HttpServer server;
  final Directory root;
  final LocalEngineAssetStore store;
  final LocalEngineAssetDownloader downloader;
  final List<String?> seenAccessKeys;
  final List<String> requestedPaths;

  Future<void> dispose() async {
    await server.close(force: true);
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  }
}

class _FailingMetadataStore extends LocalEngineAssetStore {
  _FailingMetadataStore({required super.rootDirectoryProvider});

  @override
  Future<void> saveResourceMetadata({
    required String abiDirectory,
    required LocalEngineResourceMetadata metadata,
  }) {
    throw StateError('metadata write failed');
  }
}
