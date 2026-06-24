import 'package:flutter/material.dart';

import '../domain/app_release.dart';

Future<void> showAppUpdateDialog({
  required BuildContext context,
  required AppVersionInfo currentVersion,
  required AppRelease release,
  required VoidCallback onDownload,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !release.forceUpdate,
    builder: (context) => AppUpdateDialog(
      currentVersion: currentVersion,
      release: release,
      onDownload: onDownload,
    ),
  );
}

class AppUpdateDialog extends StatelessWidget {
  const AppUpdateDialog({
    super.key,
    required this.currentVersion,
    required this.release,
    required this.onDownload,
  });

  final AppVersionInfo currentVersion;
  final AppRelease release;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final notes = release.releaseNotes.isEmpty
        ? const ['本次更新暂无详细说明']
        : release.releaseNotes;

    return AlertDialog(
      title: Text('发现新版本 v${release.versionName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '当前版本：${currentVersion.versionName} (${currentVersion.versionCode})',
            ),
            const SizedBox(height: 6),
            Text('最新版本：${release.versionName} (${release.versionCode})'),
            const SizedBox(height: 6),
            Text('安装包大小：${release.formattedApkSize}'),
            const SizedBox(height: 14),
            Text(
              '更新说明',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final note in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $note'),
              ),
          ],
        ),
      ),
      actions: [
        if (!release.forceUpdate)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('稍后'),
          ),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            onDownload();
          },
          child: const Text('下载更新'),
        ),
      ],
    );
  }
}
