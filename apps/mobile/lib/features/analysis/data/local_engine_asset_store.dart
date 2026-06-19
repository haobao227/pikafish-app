import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

typedef EngineAssetRootDirectoryProvider = Future<Directory> Function();

const _engineAssetsDirectoryName = 'engine-assets';
const _nnueFileName = 'pikafish.nnue';
const _temporaryDownloadFileName = 'pikafish.nnue.download';
const _metadataFileName = 'resource.json';

class LocalEngineAssetStoreException implements Exception {
  const LocalEngineAssetStoreException(this.message);

  final String message;

  @override
  String toString() => message;
}

String localEngineAbiDirectory({Abi? abi}) {
  return switch (abi ?? Abi.current()) {
    Abi.androidArm64 => 'android-arm64-v8a',
    Abi.androidX64 => 'android-x86_64',
    _ => throw const LocalEngineAssetStoreException('当前设备 ABI 暂不支持本地引擎资源'),
  };
}

class LocalEngineResourceMetadata {
  const LocalEngineResourceMetadata({
    required this.assetId,
    required this.engineVersion,
    required this.sizeBytes,
    required this.sha256,
    required this.downloadedAt,
  });

  factory LocalEngineResourceMetadata.fromJson(Map<String, Object?> json) {
    return LocalEngineResourceMetadata(
      assetId: _readString(json, 'assetId'),
      engineVersion: _readString(json, 'engineVersion'),
      sizeBytes: _readInt(json, 'sizeBytes'),
      sha256: _readString(json, 'sha256'),
      downloadedAt: DateTime.parse(_readString(json, 'downloadedAt')),
    );
  }

  final String assetId;
  final String engineVersion;
  final int sizeBytes;
  final String sha256;
  final DateTime downloadedAt;

  Map<String, Object?> toJson() {
    return {
      'assetId': assetId,
      'engineVersion': engineVersion,
      'sizeBytes': sizeBytes,
      'sha256': sha256,
      'downloadedAt': downloadedAt.toIso8601String(),
    };
  }
}

enum LocalEngineAssetStateKind {
  missing,
  ready,
  metadataMissing,
  integrityFailed,
}

class LocalEngineAssetState {
  const LocalEngineAssetState({
    required this.kind,
    required this.nnuePath,
    required this.metadata,
    this.message,
  });

  final LocalEngineAssetStateKind kind;
  final String? nnuePath;
  final LocalEngineResourceMetadata? metadata;
  final String? message;
}

class LocalEngineAssetStore {
  LocalEngineAssetStore({
    EngineAssetRootDirectoryProvider? rootDirectoryProvider,
  }) : _rootDirectoryProvider =
           rootDirectoryProvider ?? getApplicationSupportDirectory;

  final EngineAssetRootDirectoryProvider _rootDirectoryProvider;

  Future<LocalEngineAssetState> readState({
    required String abiDirectory,
  }) async {
    final nnue = await nnueFile(abiDirectory: abiDirectory);
    if (!await nnue.exists()) {
      return const LocalEngineAssetState(
        kind: LocalEngineAssetStateKind.missing,
        nnuePath: null,
        metadata: null,
      );
    }

    final metadata = await _readMetadata(abiDirectory: abiDirectory);
    if (metadata == null) {
      return LocalEngineAssetState(
        kind: LocalEngineAssetStateKind.metadataMissing,
        nnuePath: nnue.path,
        metadata: null,
      );
    }

    final actualSizeBytes = await nnue.length();
    if (actualSizeBytes != metadata.sizeBytes) {
      return LocalEngineAssetState(
        kind: LocalEngineAssetStateKind.integrityFailed,
        nnuePath: nnue.path,
        metadata: metadata,
        message: '权重文件大小不匹配',
      );
    }

    final actualSha256 = await sha256.bind(nnue.openRead()).first;
    if (actualSha256.toString().toLowerCase() !=
        metadata.sha256.toLowerCase()) {
      return LocalEngineAssetState(
        kind: LocalEngineAssetStateKind.integrityFailed,
        nnuePath: nnue.path,
        metadata: metadata,
        message: '权重文件 SHA256 校验失败',
      );
    }

    return LocalEngineAssetState(
      kind: LocalEngineAssetStateKind.ready,
      nnuePath: nnue.path,
      metadata: metadata,
    );
  }

  Future<void> saveResourceMetadata({
    required String abiDirectory,
    required LocalEngineResourceMetadata metadata,
  }) async {
    final file = await metadataFile(abiDirectory: abiDirectory);
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(metadata.toJson()), flush: true);
  }

  Future<void> deleteLocalResource({required String abiDirectory}) async {
    final files = [
      await nnueFile(abiDirectory: abiDirectory),
      await metadataFile(abiDirectory: abiDirectory),
      await temporaryDownloadFile(abiDirectory: abiDirectory),
    ];

    for (final file in files) {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<Directory> resourceDirectory({required String abiDirectory}) async {
    final root = await _rootDirectoryProvider();
    return Directory('${root.path}/$_engineAssetsDirectoryName/$abiDirectory');
  }

  Future<File> nnueFile({required String abiDirectory}) async {
    final directory = await resourceDirectory(abiDirectory: abiDirectory);
    return File('${directory.path}/$_nnueFileName');
  }

  Future<File> temporaryDownloadFile({required String abiDirectory}) async {
    final directory = await resourceDirectory(abiDirectory: abiDirectory);
    return File('${directory.path}/$_temporaryDownloadFileName');
  }

  Future<File> metadataFile({required String abiDirectory}) async {
    final directory = await resourceDirectory(abiDirectory: abiDirectory);
    return File('${directory.path}/$_metadataFileName');
  }

  Future<LocalEngineResourceMetadata?> _readMetadata({
    required String abiDirectory,
  }) async {
    final file = await metadataFile(abiDirectory: abiDirectory);
    if (!await file.exists()) {
      return null;
    }

    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, Object?>) {
        return null;
      }
      return LocalEngineResourceMetadata.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
}

int _readInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw FormatException('$key must be an int');
}

String _readString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw FormatException('$key must be a string');
}
