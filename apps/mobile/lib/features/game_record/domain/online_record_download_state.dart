import 'game_record.dart';
import 'online_record.dart';

enum OnlineRecordDownloadAction { download, update }

enum OnlineRecordDownloadStateKind {
  notDownloaded,
  downloaded,
  updateAvailable,
  locked,
}

class OnlineRecordDownloadState {
  const OnlineRecordDownloadState({
    required this.kind,
    required this.action,
    required this.primaryLabel,
    required this.description,
    required this.localVersion,
  });

  final OnlineRecordDownloadStateKind kind;
  final OnlineRecordDownloadAction? action;
  final String primaryLabel;
  final String? description;
  final int? localVersion;

  bool get canSubmit => action != null;
}

class OnlineRecordDownloadRequest {
  const OnlineRecordDownloadRequest({
    required this.record,
    required this.action,
  });

  final OnlineRecordSummary record;
  final OnlineRecordDownloadAction action;

  bool get isUpdate => action == OnlineRecordDownloadAction.update;
}

OnlineRecordDownloadState resolveOnlineRecordDownloadState({
  required OnlineRecordSummary record,
  required Iterable<GameRecord> savedRecords,
}) {
  if (record.locked) {
    return const OnlineRecordDownloadState(
      kind: OnlineRecordDownloadStateKind.locked,
      action: null,
      primaryLabel: '已锁定',
      description: null,
      localVersion: null,
    );
  }

  GameRecord? localRecord;
  for (final savedRecord in savedRecords) {
    if (savedRecord.remoteRecordId == record.id) {
      localRecord = savedRecord;
      break;
    }
  }

  if (localRecord == null) {
    return const OnlineRecordDownloadState(
      kind: OnlineRecordDownloadStateKind.notDownloaded,
      action: OnlineRecordDownloadAction.download,
      primaryLabel: '下载',
      description: null,
      localVersion: null,
    );
  }

  final localVersion = localRecord.remoteVersion ?? 0;
  if (record.version > localVersion) {
    return OnlineRecordDownloadState(
      kind: OnlineRecordDownloadStateKind.updateAvailable,
      action: OnlineRecordDownloadAction.update,
      primaryLabel: '更新',
      description: '可更新 v$localVersion -> v${record.version}',
      localVersion: localVersion,
    );
  }

  return OnlineRecordDownloadState(
    kind: OnlineRecordDownloadStateKind.downloaded,
    action: null,
    primaryLabel: '已下载',
    description: '已下载 v$localVersion',
    localVersion: localVersion,
  );
}
