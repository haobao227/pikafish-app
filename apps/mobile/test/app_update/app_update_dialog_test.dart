import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/app_update/domain/app_release.dart';
import 'package:pikafish_mobile/features/app_update/presentation/app_update_dialog.dart';

void main() {
  testWidgets(
    'app update dialog displays release notes and triggers download',
    (tester) async {
      var downloadTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  showAppUpdateDialog(
                    context: context,
                    currentVersion: const AppVersionInfo(
                      versionName: '0.1.0',
                      versionCode: 1,
                    ),
                    release: _release(),
                    onDownload: () {
                      downloadTapped = true;
                    },
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('发现新版本 v0.1.1'), findsOneWidget);
      expect(find.text('当前版本：0.1.0 (1)'), findsOneWidget);
      expect(find.text('最新版本：0.1.1 (2)'), findsOneWidget);
      expect(find.text('安装包大小：1.0 KB'), findsOneWidget);
      expect(find.textContaining('新增检查更新'), findsOneWidget);

      await tester.tap(find.text('下载更新'));
      await tester.pumpAndSettle();

      expect(downloadTapped, isTrue);
    },
  );
}

AppRelease _release() {
  return AppRelease(
    platform: 'android',
    versionName: '0.1.1',
    versionCode: 2,
    apkUrl: Uri.parse('https://download.example.test/pikafish.apk'),
    apkSizeBytes: 1024,
    sha256: null,
    forceUpdate: false,
    releaseNotes: const ['新增检查更新'],
    publishedAt: DateTime.parse('2026-06-24T12:00:00.000+08:00'),
  );
}
