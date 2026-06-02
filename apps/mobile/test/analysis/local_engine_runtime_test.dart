import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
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

        final runtime = AssetLocalEngineRuntime(
          abi: Abi.androidX64,
          directoryProvider: () async => codeCache,
          assetLoader: (_) async =>
              ByteData.view(Uint8List.fromList(const [1, 2, 3]).buffer),
          commandRunner: (_, _) async => ProcessResult(0, 0, '', ''),
        );

        final paths = await runtime.prepare();

        expect(paths.workingDirectory, contains('/cache/pikafish_engine/'));
        expect(paths.workingDirectory, isNot(contains('/code_cache/')));
        expect(paths.executablePath, contains('/cache/pikafish_engine/'));
        expect(await File(paths.executablePath).exists(), isTrue);
        expect(await File(paths.nnuePath).exists(), isTrue);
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

      final runtime = AssetLocalEngineRuntime(
        abi: Abi.androidX64,
        directoryProvider: () async => codeCache,
        nativeLibraryDirectoryProvider: () async => nativeLibraryDirectory.path,
        assetLoader: (_) async =>
            ByteData.view(Uint8List.fromList(const [1, 2, 3]).buffer),
        commandRunner: (_, _) async => ProcessResult(0, 0, '', ''),
      );

      final paths = await runtime.prepare();

      expect(paths.executablePath, nativeExecutable.path);
      expect(paths.workingDirectory, contains('/cache/pikafish_engine/'));
      expect(
        await File('${paths.workingDirectory}/pikafish').exists(),
        isFalse,
      );
      expect(await File(paths.nnuePath).exists(), isTrue);
    });

    test('allows consecutive UCI writes without binding stdin', () async {
      final tempRoot = await Directory.systemTemp.createTemp(
        'pikafish-stdin-test-',
      );
      addTearDown(() => tempRoot.delete(recursive: true));
      final script = File('${tempRoot.path}/echo_stdin.dart');
      await script.writeAsString('''
import 'dart:io';

Future<void> main() async {
  await stdin.drain<void>();
}
''');
      final process = await Process.start(Platform.resolvedExecutable, [
        script.path,
      ]);
      final uciProcess = IoUciProcess(process);
      addTearDown(uciProcess.kill);

      expect(() {
        uciProcess.writeLine('uci');
        uciProcess.writeLine('isready');
      }, returnsNormally);
    });
  });
}
