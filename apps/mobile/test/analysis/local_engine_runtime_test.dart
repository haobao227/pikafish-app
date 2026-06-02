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
  });
}
