import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_store.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_runtime.dart';

void main() {
  group('AssetLocalEngineRuntime', () {
    test(
      'uses Android cache sibling instead of code_cache for executable',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp(
          'pikafish-runtime-test-',
        );
        addTearDown(() => tempRoot.delete(recursive: true));
        final codeCache = Directory('${tempRoot.path}/code_cache');
        await codeCache.create();
        final nnue = File(
          '${tempRoot.path}/cache/engine-assets/android-x86_64/pikafish.nnue',
        );
        await nnue.parent.create(recursive: true);
        await nnue.writeAsBytes(const [4, 5, 6]);

        final runtime = AssetLocalEngineRuntime(
          abi: Abi.androidX64,
          directoryProvider: () async => codeCache,
          engineAssetDirectoryProvider: () async =>
              Directory('${tempRoot.path}/cache'),
          assetLoader: (_) async =>
              ByteData.view(Uint8List.fromList(const [1, 2, 3]).buffer),
          commandRunner: (_, _) async => ProcessResult(0, 0, '', ''),
        );

        final paths = await runtime.prepare();

        expect(paths.workingDirectory, contains('/cache/pikafish_engine/'));
        expect(paths.workingDirectory, isNot(contains('/code_cache/')));
        expect(paths.executablePath, contains('/cache/pikafish_engine/'));
        expect(await File(paths.executablePath).exists(), isTrue);
        expect(
          paths.nnuePath,
          contains('/cache/engine-assets/android-x86_64/pikafish.nnue'),
        );
        expect(await File(paths.nnuePath).exists(), isTrue);
        expect(await File(paths.nnuePath).readAsBytes(), const [4, 5, 6]);
      },
    );

    test(
      'uses NNUE downloaded by LocalEngineAssetStore from the same root',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp(
          'pikafish-runtime-store-test-',
        );
        addTearDown(() => tempRoot.delete(recursive: true));
        final store = LocalEngineAssetStore(
          rootDirectoryProvider: () async => tempRoot,
        );
        final nnue = await store.nnueFile(abiDirectory: 'android-x86_64');
        await nnue.parent.create(recursive: true);
        await nnue.writeAsBytes(const [4, 5, 6]);
        await store.saveResourceMetadata(
          abiDirectory: 'android-x86_64',
          metadata: LocalEngineResourceMetadata(
            assetId: 'android-x86_64-nnue',
            engineVersion: '2026-06-18',
            sizeBytes: 3,
            sha256:
                '787c798e39a5bc1910355bae6d0cd87a36b2e10fd0202a83e3bb6b005da83472',
            downloadedAt: DateTime.parse('2026-06-18T12:30:00Z'),
          ),
        );

        final runtime = AssetLocalEngineRuntime(
          abi: Abi.androidX64,
          directoryProvider: () async => tempRoot,
          engineAssetDirectoryProvider: () async => tempRoot,
          assetLoader: (_) async =>
              ByteData.view(Uint8List.fromList(const [1, 2, 3]).buffer),
          commandRunner: (_, _) async => ProcessResult(0, 0, '', ''),
        );

        final paths = await runtime.prepare();

        expect(paths.nnuePath, nnue.path);
        expect(await File(paths.nnuePath).readAsBytes(), const [4, 5, 6]);
        expect(paths.workingDirectory, contains('/pikafish_engine/'));
      },
    );

    test('uses extracted native library executable when available', () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'pikafish-runtime-test-',
      );
      addTearDown(() => tempRoot.delete(recursive: true));
      final codeCache = Directory('${tempRoot.path}/code_cache');
      await codeCache.create();
      final nativeLibraryDirectory = Directory('${tempRoot.path}/native-libs');
      await nativeLibraryDirectory.create();
      final nativeExecutable = File(
        '${nativeLibraryDirectory.path}/libpikafish.so',
      );
      await nativeExecutable.writeAsBytes(const [9, 8, 7]);
      final nnue = File(
        '${tempRoot.path}/cache/engine-assets/android-x86_64/pikafish.nnue',
      );
      await nnue.parent.create(recursive: true);
      await nnue.writeAsBytes(const [4, 5, 6]);

      final runtime = AssetLocalEngineRuntime(
        abi: Abi.androidX64,
        directoryProvider: () async => codeCache,
        engineAssetDirectoryProvider: () async =>
            Directory('${tempRoot.path}/cache'),
        nativeLibraryDirectoryProvider: () async => nativeLibraryDirectory.path,
        assetLoader: (_) async => throw StateError('asset loader unused'),
        commandRunner: (_, _) async => ProcessResult(0, 0, '', ''),
      );

      final paths = await runtime.prepare();

      expect(paths.executablePath, nativeExecutable.path);
      expect(paths.workingDirectory, contains('/cache/pikafish_engine/'));
      expect(
        await File('${paths.workingDirectory}/pikafish').exists(),
        isFalse,
      );
      expect(
        paths.nnuePath,
        contains('/cache/engine-assets/android-x86_64/pikafish.nnue'),
      );
      expect(await File(paths.nnuePath).exists(), isTrue);
      expect(await File(paths.nnuePath).readAsBytes(), const [4, 5, 6]);
    });

    test('throws when downloaded NNUE is missing', () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'pikafish-runtime-test-',
      );
      addTearDown(() => tempRoot.delete(recursive: true));
      final codeCache = Directory('${tempRoot.path}/code_cache');
      await codeCache.create();

      final runtime = AssetLocalEngineRuntime(
        abi: Abi.androidX64,
        directoryProvider: () async => codeCache,
        engineAssetDirectoryProvider: () async =>
            Directory('${tempRoot.path}/cache'),
        assetLoader: (_) async =>
            ByteData.view(Uint8List.fromList(const [1, 2, 3]).buffer),
        commandRunner: (_, _) async => ProcessResult(0, 0, '', ''),
      );

      await expectLater(
        runtime.prepare(),
        throwsA(
          isA<LocalEngineRuntimeException>().having(
            (error) => error.message,
            'message',
            contains('请先下载本地引擎权重'),
          ),
        ),
      );
    });

    test('allows consecutive UCI writes without binding stdin', () async {
      final process = await _startStdinDrainingProcess();
      final uciProcess = IoUciProcess(process);
      addTearDown(uciProcess.kill);

      expect(() {
        uciProcess.writeLine('uci');
        uciProcess.writeLine('isready');
      }, returnsNormally);
      await process.stdin.flush().timeout(const Duration(seconds: 5));
      await process.stdin.close().timeout(const Duration(seconds: 5));
      expect(await process.exitCode.timeout(const Duration(seconds: 5)), 0);
    });
  });
}

Future<Process> _startStdinDrainingProcess() {
  if (Platform.isWindows) {
    return Process.start('cmd', ['/c', 'more > NUL']);
  }
  return Process.start('/bin/sh', ['-c', 'cat >/dev/null']);
}
