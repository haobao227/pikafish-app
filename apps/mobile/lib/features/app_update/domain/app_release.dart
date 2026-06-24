class AppRelease {
  const AppRelease({
    required this.platform,
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.apkSizeBytes,
    required this.sha256,
    required this.forceUpdate,
    required this.releaseNotes,
    required this.publishedAt,
  });

  final String platform;
  final String versionName;
  final int versionCode;
  final Uri apkUrl;
  final int apkSizeBytes;
  final String? sha256;
  final bool forceUpdate;
  final List<String> releaseNotes;
  final DateTime publishedAt;

  String get formattedApkSize {
    if (apkSizeBytes < 1024) {
      return '$apkSizeBytes B';
    }
    if (apkSizeBytes < 1024 * 1024) {
      return '${(apkSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(apkSizeBytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}

class AppVersionInfo {
  const AppVersionInfo({required this.versionName, required this.versionCode});

  final String versionName;
  final int versionCode;
}

abstract class AppUpdateRepository {
  Future<AppRelease> loadLatestRelease({String platform = 'android'});
}
