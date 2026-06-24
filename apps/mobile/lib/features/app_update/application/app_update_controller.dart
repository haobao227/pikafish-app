import 'package:package_info_plus/package_info_plus.dart';

import '../domain/app_release.dart';

typedef AppVersionProvider = Future<AppVersionInfo> Function();

class AppUpdateController {
  const AppUpdateController({
    required AppUpdateRepository repository,
    AppVersionProvider? currentVersionProvider,
  }) : _repository = repository,
       _currentVersionProvider =
           currentVersionProvider ?? currentAppVersionFromPlatform;

  final AppUpdateRepository _repository;
  final AppVersionProvider _currentVersionProvider;

  Future<AppUpdateCheckResult> checkForUpdate({
    String platform = 'android',
  }) async {
    final currentVersion = await _currentVersionProvider();
    try {
      final release = await _repository.loadLatestRelease(platform: platform);
      if (release.versionCode > currentVersion.versionCode) {
        return AppUpdateCheckResult.updateAvailable(
          currentVersion: currentVersion,
          release: release,
        );
      }
      return AppUpdateCheckResult.noUpdate(currentVersion: currentVersion);
    } catch (_) {
      return AppUpdateCheckResult.failed(currentVersion: currentVersion);
    }
  }
}

class AppUpdateCheckResult {
  const AppUpdateCheckResult._({
    required this.currentVersion,
    required this.release,
    required this.updateAvailable,
    required this.message,
  });

  factory AppUpdateCheckResult.updateAvailable({
    required AppVersionInfo currentVersion,
    required AppRelease release,
  }) {
    return AppUpdateCheckResult._(
      currentVersion: currentVersion,
      release: release,
      updateAvailable: true,
      message: null,
    );
  }

  factory AppUpdateCheckResult.noUpdate({
    required AppVersionInfo currentVersion,
  }) {
    return AppUpdateCheckResult._(
      currentVersion: currentVersion,
      release: null,
      updateAvailable: false,
      message: '当前已是最新版本',
    );
  }

  factory AppUpdateCheckResult.failed({
    required AppVersionInfo currentVersion,
  }) {
    return AppUpdateCheckResult._(
      currentVersion: currentVersion,
      release: null,
      updateAvailable: false,
      message: '检查更新失败，请稍后再试',
    );
  }

  final AppVersionInfo currentVersion;
  final AppRelease? release;
  final bool updateAvailable;
  final String? message;
}

Future<AppVersionInfo> currentAppVersionFromPlatform() async {
  final packageInfo = await PackageInfo.fromPlatform();
  return AppVersionInfo(
    versionName: packageInfo.version,
    versionCode: int.tryParse(packageInfo.buildNumber) ?? 0,
  );
}
