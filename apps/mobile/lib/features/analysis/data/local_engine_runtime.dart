import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

abstract interface class LocalEngineRuntime {
  Future<LocalEnginePaths> prepare();
}

class LocalEnginePaths {
  const LocalEnginePaths({
    required this.executablePath,
    required this.nnuePath,
    required this.workingDirectory,
  });

  final String executablePath;
  final String nnuePath;
  final String workingDirectory;
}

abstract interface class UciProcess {
  Stream<String> get stdoutLines;

  Stream<String> get stderrLines;

  Future<int> get exitCode;

  void writeLine(String line);

  bool kill();
}

typedef UciProcessStarter =
    Future<UciProcess> Function(
      String executablePath, {
      required String workingDirectory,
    });

typedef LocalEngineAssetLoader = Future<ByteData> Function(String assetPath);

typedef RuntimeDirectoryProvider = Future<Directory> Function();

typedef EngineAssetDirectoryProvider = Future<Directory> Function();

typedef NativeLibraryDirectoryProvider = Future<String?> Function();

typedef CommandRunner =
    Future<ProcessResult> Function(String executable, List<String> arguments);

const _runtimeChannel = MethodChannel('pikafish/runtime');

Future<UciProcess> startUciProcess(
  String executablePath, {
  required String workingDirectory,
}) async {
  final process = await Process.start(
    executablePath,
    const [],
    workingDirectory: workingDirectory,
  );
  return IoUciProcess(process);
}

class IoUciProcess implements UciProcess {
  IoUciProcess(this._process);

  final Process _process;

  @override
  Stream<String> get stdoutLines {
    return _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());
  }

  @override
  Stream<String> get stderrLines {
    return _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter());
  }

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  void writeLine(String line) {
    _process.stdin.writeln(line);
  }

  @override
  bool kill() {
    return _process.kill();
  }
}

class AssetLocalEngineRuntime implements LocalEngineRuntime {
  AssetLocalEngineRuntime({
    LocalEngineAssetLoader? assetLoader,
    RuntimeDirectoryProvider? directoryProvider,
    EngineAssetDirectoryProvider? engineAssetDirectoryProvider,
    NativeLibraryDirectoryProvider? nativeLibraryDirectoryProvider,
    CommandRunner? commandRunner,
    Abi? abi,
  }) : _assetLoader = assetLoader ?? rootBundle.load,
       _directoryProvider = directoryProvider ?? _defaultRuntimeDirectory,
       _engineAssetDirectoryProvider =
           engineAssetDirectoryProvider ?? getApplicationSupportDirectory,
       _nativeLibraryDirectoryProvider =
           nativeLibraryDirectoryProvider ?? _defaultNativeLibraryDirectory,
       _commandRunner = commandRunner ?? Process.run,
       _abi = abi;

  final LocalEngineAssetLoader _assetLoader;
  final RuntimeDirectoryProvider _directoryProvider;
  final EngineAssetDirectoryProvider _engineAssetDirectoryProvider;
  final NativeLibraryDirectoryProvider _nativeLibraryDirectoryProvider;
  final CommandRunner _commandRunner;
  final Abi? _abi;

  @override
  Future<LocalEnginePaths> prepare() async {
    final abiDirectory = _assetDirectoryForAbi(_abi ?? Abi.current());
    final runtimeRoot = _executableRuntimeRoot(await _directoryProvider());
    final engineAssetRoot = await _engineAssetDirectoryProvider();
    final runtimeDirectory = Directory('${runtimeRoot.path}/pikafish_engine');
    final targetDirectory = Directory('${runtimeDirectory.path}/$abiDirectory');
    await targetDirectory.create(recursive: true);

    final nnue = File(
      '${engineAssetRoot.path}/engine-assets/$abiDirectory/pikafish.nnue',
    );
    if (!await nnue.exists()) {
      throw LocalEngineRuntimeException('请先下载本地引擎权重：${nnue.path}');
    }

    final executable = await _resolveExecutable(
      abiDirectory: abiDirectory,
      targetDirectory: targetDirectory,
    );

    return LocalEnginePaths(
      executablePath: executable.path,
      nnuePath: nnue.path,
      workingDirectory: targetDirectory.path,
    );
  }

  Future<void> _copyAssetIfChanged(String assetPath, File target) async {
    final bytes = await _assetLoader(assetPath);
    final data = bytes.buffer.asUint8List(
      bytes.offsetInBytes,
      bytes.lengthInBytes,
    );

    if (await target.exists() && await target.length() == data.length) {
      return;
    }

    await target.writeAsBytes(data, flush: true);
  }

  Future<File> _resolveExecutable({
    required String abiDirectory,
    required Directory targetDirectory,
  }) async {
    final nativeLibraryDirectory = await _nativeLibraryDirectoryProvider();
    if (nativeLibraryDirectory != null && nativeLibraryDirectory.isNotEmpty) {
      final executable = File('$nativeLibraryDirectory/libpikafish.so');
      if (await executable.exists()) {
        return executable;
      }
      throw LocalEngineRuntimeException('未找到内置本地引擎：${executable.path}');
    }

    final executable = File('${targetDirectory.path}/pikafish');
    await _copyAssetIfChanged(
      'assets/engine/$abiDirectory/pikafish',
      executable,
    );
    await _makeExecutable(executable);
    return executable;
  }

  Future<void> _makeExecutable(File file) async {
    if (Platform.isWindows) {
      return;
    }

    final result = await _commandRunner('chmod', ['755', file.path]);
    if (result.exitCode != 0) {
      throw LocalEngineRuntimeException('无法设置本地引擎执行权限：${result.stderr}');
    }
  }

  static String _assetDirectoryForAbi(Abi abi) {
    return switch (abi) {
      Abi.androidX64 => 'android-x86_64',
      Abi.androidArm64 => 'android-arm64-v8a',
      _ => throw LocalEngineRuntimeException('当前设备 ABI 暂不支持本地引擎：$abi'),
    };
  }

  static Directory _executableRuntimeRoot(Directory root) {
    final normalizedPath = root.path.replaceAll(r'\', '/');
    if (normalizedPath.endsWith('/code_cache')) {
      return Directory('${root.parent.path}/cache');
    }
    return root;
  }
}

class LocalEngineRuntimeException implements Exception {
  const LocalEngineRuntimeException(this.message);

  final String message;

  @override
  String toString() => message;
}

Future<Directory> _defaultRuntimeDirectory() async {
  return Directory.systemTemp;
}

Future<String?> _defaultNativeLibraryDirectory() async {
  if (!Platform.isAndroid) {
    return null;
  }
  return _runtimeChannel.invokeMethod<String>('nativeLibraryDir');
}
