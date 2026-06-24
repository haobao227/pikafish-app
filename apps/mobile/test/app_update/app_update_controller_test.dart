import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/app_update/application/app_update_controller.dart';
import 'package:pikafish_mobile/features/app_update/domain/app_release.dart';

void main() {
  test('reports update available when server versionCode is newer', () async {
    final controller = AppUpdateController(
      repository: _FakeRepository(_release(versionCode: 2)),
      currentVersionProvider: () async =>
          const AppVersionInfo(versionName: '0.1.0', versionCode: 1),
    );

    final result = await controller.checkForUpdate();

    expect(result.updateAvailable, isTrue);
    expect(result.release?.versionName, '0.1.2');
    expect(result.currentVersion.versionCode, 1);
  });

  test('reports no update when server versionCode is not newer', () async {
    final controller = AppUpdateController(
      repository: _FakeRepository(_release(versionCode: 1)),
      currentVersionProvider: () async =>
          const AppVersionInfo(versionName: '0.1.0', versionCode: 1),
    );

    final result = await controller.checkForUpdate();

    expect(result.updateAvailable, isFalse);
    expect(result.release, isNull);
    expect(result.message, '当前已是最新版本');
  });

  test('returns a Chinese failure message when update check fails', () async {
    final controller = AppUpdateController(
      repository: _FailingRepository(),
      currentVersionProvider: () async =>
          const AppVersionInfo(versionName: '0.1.0', versionCode: 1),
    );

    final result = await controller.checkForUpdate();

    expect(result.updateAvailable, isFalse);
    expect(result.message, '检查更新失败，请稍后再试');
  });
}

AppRelease _release({required int versionCode}) {
  return AppRelease(
    platform: 'android',
    versionName: '0.1.$versionCode',
    versionCode: versionCode,
    apkUrl: Uri.parse('https://download.example.test/pikafish.apk'),
    apkSizeBytes: 1024,
    sha256: null,
    forceUpdate: false,
    releaseNotes: const ['测试更新说明'],
    publishedAt: DateTime.parse('2026-06-24T12:00:00.000+08:00'),
  );
}

class _FakeRepository implements AppUpdateRepository {
  _FakeRepository(this.release);

  final AppRelease release;

  @override
  Future<AppRelease> loadLatestRelease({String platform = 'android'}) async {
    return release;
  }
}

class _FailingRepository implements AppUpdateRepository {
  @override
  Future<AppRelease> loadLatestRelease({String platform = 'android'}) {
    throw Exception('network failed');
  }
}
