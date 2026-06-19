class LocalEngineAssetManifest {
  const LocalEngineAssetManifest({
    required this.version,
    required this.updatedAt,
    required this.assets,
  });

  factory LocalEngineAssetManifest.fromJson(Map<String, Object?> json) {
    final assetsJson = json['assets'];
    if (assetsJson is! List) {
      throw const FormatException('assets must be a list');
    }

    return LocalEngineAssetManifest(
      version: _readInt(json, 'version'),
      updatedAt: DateTime.parse(_readString(json, 'updatedAt')),
      assets: assetsJson
          .map((asset) {
            if (asset is! Map<String, Object?>) {
              throw const FormatException('asset must be an object');
            }
            return LocalEngineRemoteAsset.fromJson(asset);
          })
          .toList(growable: false),
    );
  }

  final int version;
  final DateTime updatedAt;
  final List<LocalEngineRemoteAsset> assets;

  LocalEngineRemoteAsset? assetForAbi(String abi) {
    for (final asset in assets) {
      if (asset.platform == 'android' &&
          asset.type == 'nnue' &&
          asset.abi == abi) {
        return asset;
      }
    }
    return null;
  }
}

class LocalEngineRemoteAsset {
  const LocalEngineRemoteAsset({
    required this.id,
    required this.type,
    required this.platform,
    required this.abi,
    required this.engineVersion,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.downloadUrl,
    required this.minAppVersion,
    required this.requiredEntitlement,
  });

  factory LocalEngineRemoteAsset.fromJson(Map<String, Object?> json) {
    return LocalEngineRemoteAsset(
      id: _readString(json, 'id'),
      type: _readString(json, 'type'),
      platform: _readString(json, 'platform'),
      abi: _readString(json, 'abi'),
      engineVersion: _readString(json, 'engineVersion'),
      fileName: _readString(json, 'fileName'),
      sizeBytes: _readInt(json, 'sizeBytes'),
      sha256: _readString(json, 'sha256'),
      downloadUrl: _readString(json, 'downloadUrl'),
      minAppVersion: _readString(json, 'minAppVersion'),
      requiredEntitlement: _readNullableString(json, 'requiredEntitlement'),
    );
  }

  final String id;
  final String type;
  final String platform;
  final String abi;
  final String engineVersion;
  final String fileName;
  final int sizeBytes;
  final String sha256;
  final String downloadUrl;
  final String minAppVersion;
  final String? requiredEntitlement;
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

String? _readNullableString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null || value is String) {
    return value as String?;
  }
  throw FormatException('$key must be a string or null');
}
