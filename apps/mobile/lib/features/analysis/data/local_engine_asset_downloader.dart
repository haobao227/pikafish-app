import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_manifest.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_store.dart';

class LocalEngineAssetDownloadException implements Exception {
  const LocalEngineAssetDownloadException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'LocalEngineAssetDownloadException($code): $message';
}

typedef LocalEngineAssetDownloadProgress = void Function(int percent);

class LocalEngineAssetDownloader {
  LocalEngineAssetDownloader({
    required Uri serverBaseUri,
    required String accessKey,
    required LocalEngineAssetStore store,
    HttpClient Function()? clientFactory,
  }) : _serverBaseUri = _normalizeServerBaseUri(serverBaseUri),
       _accessKey = accessKey.trim(),
       _store = store,
       _clientFactory = clientFactory ?? HttpClient.new;

  final Uri _serverBaseUri;
  final String _accessKey;
  final LocalEngineAssetStore _store;
  final HttpClient Function() _clientFactory;

  Future<LocalEngineAssetManifest> loadManifest() async {
    final uri = _serverBaseUri.resolve('/api/engine-assets/manifest');
    final response = await _get(uri, phase: 'manifest');
    try {
      final decoded = jsonDecode(utf8.decode(response));
      if (decoded is! Map<String, Object?> || decoded['ok'] != true) {
        throw const FormatException('manifest response must be ok');
      }
      final manifest = decoded['manifest'];
      if (manifest is! Map<String, Object?>) {
        throw const FormatException('manifest must be an object');
      }
      return LocalEngineAssetManifest.fromJson(manifest);
    } on FormatException catch (error) {
      throw LocalEngineAssetDownloadException(
        'manifest_invalid',
        error.message,
      );
    }
  }

  Future<LocalEngineResourceMetadata> downloadForAbi({
    required String abiDirectory,
    LocalEngineAssetDownloadProgress? onDownloadProgress,
  }) async {
    final manifest = await loadManifest();
    final asset = manifest.assetForAbi(_manifestAbiForDirectory(abiDirectory));
    if (asset == null) {
      throw const LocalEngineAssetDownloadException(
        'asset_missing',
        '当前设备没有可下载的本地引擎权重',
      );
    }

    final temporaryDownload = await _store.temporaryDownloadFile(
      abiDirectory: abiDirectory,
    );
    if (await temporaryDownload.exists()) {
      await temporaryDownload.delete();
    }
    await temporaryDownload.parent.create(recursive: true);

    try {
      final digest = await _downloadToFile(
        uri: _resolveDownloadUri(asset.downloadUrl),
        destination: temporaryDownload,
        expectedSizeBytes: asset.sizeBytes,
        onDownloadProgress: onDownloadProgress,
      );
      final actualSizeBytes = await temporaryDownload.length();
      if (actualSizeBytes != asset.sizeBytes) {
        throw const LocalEngineAssetDownloadException(
          'download_size_mismatch',
          '下载的本地引擎权重大小不匹配',
        );
      }
      if (digest != asset.sha256.toLowerCase()) {
        throw const LocalEngineAssetDownloadException(
          'download_sha256_mismatch',
          '下载的本地引擎权重校验失败',
        );
      }

      final metadata = LocalEngineResourceMetadata(
        assetId: asset.id,
        engineVersion: asset.engineVersion,
        sizeBytes: asset.sizeBytes,
        sha256: asset.sha256,
        downloadedAt: DateTime.now().toUtc(),
      );
      await _replaceLocalResource(
        abiDirectory: abiDirectory,
        temporaryDownload: temporaryDownload,
        metadata: metadata,
      );
      return metadata;
    } catch (_) {
      if (await temporaryDownload.exists()) {
        await temporaryDownload.delete();
      }
      rethrow;
    }
  }

  Future<List<int>> _get(Uri uri, {required String phase}) async {
    final client = _clientFactory();
    try {
      final request = await client.getUrl(uri);
      _applyAccessKey(request);
      final response = await request.close();
      final bytes = await _readResponseBytes(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw LocalEngineAssetDownloadException(
          '${phase}_http_${response.statusCode}',
          _responseMessage(bytes, fallback: '请求本地引擎资源失败'),
        );
      }
      return bytes;
    } on LocalEngineAssetDownloadException {
      rethrow;
    } catch (error) {
      throw LocalEngineAssetDownloadException(
        '${phase}_network',
        error.toString(),
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _downloadToFile({
    required Uri uri,
    required File destination,
    required int expectedSizeBytes,
    LocalEngineAssetDownloadProgress? onDownloadProgress,
  }) async {
    final client = _clientFactory();
    IOSink? output;
    try {
      final request = await client.getUrl(uri);
      _applyAccessKey(request);
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final bytes = await _readResponseBytes(response);
        throw LocalEngineAssetDownloadException(
          'download_http_${response.statusCode}',
          _responseMessage(bytes, fallback: '下载本地引擎权重失败'),
        );
      }

      final digestSink = _DigestSink();
      final hashSink = sha256.startChunkedConversion(digestSink);
      output = destination.openWrite();
      var receivedBytes = 0;
      var lastPercent = -1;
      void reportProgress(int percent) {
        if (percent == lastPercent) {
          return;
        }
        lastPercent = percent;
        onDownloadProgress?.call(percent);
      }

      reportProgress(0);
      await for (final chunk in response) {
        hashSink.add(chunk);
        output.add(chunk);
        receivedBytes += chunk.length;
        if (expectedSizeBytes > 0) {
          final percent = ((receivedBytes * 100) / expectedSizeBytes)
              .floor()
              .clamp(0, 100)
              .toInt();
          reportProgress(percent);
        }
      }
      hashSink.close();
      await output.close();
      output = null;
      reportProgress(100);
      return digestSink.digest.toString();
    } on LocalEngineAssetDownloadException {
      rethrow;
    } catch (error) {
      throw LocalEngineAssetDownloadException(
        'download_network',
        error.toString(),
      );
    } finally {
      if (output != null) {
        await output.close();
      }
      client.close(force: true);
    }
  }

  void _applyAccessKey(HttpClientRequest request) {
    if (_accessKey.isNotEmpty) {
      request.headers.set('x-access-key', _accessKey);
      request.headers.set('x-user-key', _accessKey);
    }
  }

  Uri _resolveDownloadUri(String downloadUrl) {
    final uri = Uri.parse(downloadUrl);
    final resolved = uri.hasScheme ? uri : _serverBaseUri.resolveUri(uri);
    if (!_isSameOrigin(resolved, _serverBaseUri)) {
      throw const LocalEngineAssetDownloadException(
        'download_url_not_allowed',
        '本地引擎资源下载地址不安全',
      );
    }
    return resolved;
  }

  Future<void> _replaceLocalResource({
    required String abiDirectory,
    required File temporaryDownload,
    required LocalEngineResourceMetadata metadata,
  }) async {
    final nnue = await _store.nnueFile(abiDirectory: abiDirectory);
    await nnue.parent.create(recursive: true);
    final backup = File('${nnue.path}.backup');
    if (await backup.exists()) {
      await backup.delete();
    }

    var oldFileBackedUp = false;
    var newFileInstalled = false;
    try {
      if (await nnue.exists()) {
        await nnue.rename(backup.path);
        oldFileBackedUp = true;
      }

      await temporaryDownload.rename(nnue.path);
      newFileInstalled = true;
      await _store.saveResourceMetadata(
        abiDirectory: abiDirectory,
        metadata: metadata,
      );

      if (await backup.exists()) {
        await backup.delete();
      }
    } catch (_) {
      if (newFileInstalled && await nnue.exists()) {
        await nnue.delete();
      }
      if (oldFileBackedUp && await backup.exists()) {
        await backup.rename(nnue.path);
      }
      rethrow;
    }
  }
}

bool _isSameOrigin(Uri left, Uri right) {
  return left.scheme == right.scheme &&
      left.host == right.host &&
      _effectivePort(left) == _effectivePort(right);
}

int _effectivePort(Uri uri) {
  if (uri.hasPort) {
    return uri.port;
  }
  return switch (uri.scheme) {
    'http' => 80,
    'https' => 443,
    _ => -1,
  };
}

Uri _normalizeServerBaseUri(Uri uri) {
  final scheme = switch (uri.scheme) {
    'ws' => 'http',
    'wss' => 'https',
    _ => uri.scheme,
  };
  return Uri(
    scheme: scheme,
    userInfo: uri.userInfo,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
  );
}

String _manifestAbiForDirectory(String abiDirectory) {
  return switch (abiDirectory) {
    'android-arm64-v8a' => 'arm64-v8a',
    'android-x86_64' => 'x86_64',
    _ => abiDirectory,
  };
}

Future<List<int>> _readResponseBytes(HttpClientResponse response) {
  return response.fold<List<int>>(
    <int>[],
    (buffer, chunk) => buffer..addAll(chunk),
  );
}

String _responseMessage(List<int> bytes, {required String fallback}) {
  if (bytes.isEmpty) {
    return fallback;
  }
  final text = utf8.decode(bytes, allowMalformed: true).trim();
  return text.isEmpty ? fallback : text;
}

class _DigestSink implements Sink<Digest> {
  Digest? _digest;

  Digest get digest => _digest!;

  @override
  void add(Digest data) {
    _digest = data;
  }

  @override
  void close() {}
}
