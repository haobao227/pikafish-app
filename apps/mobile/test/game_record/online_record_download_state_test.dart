import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record_download_state.dart';

void main() {
  group('resolveOnlineRecordDownloadState', () {
    test('locked online record cannot be downloaded', () {
      final state = resolveOnlineRecordDownloadState(
        record: _onlineRecord(locked: true),
        savedRecords: const [],
      );

      expect(state.kind, OnlineRecordDownloadStateKind.locked);
      expect(state.action, isNull);
      expect(state.primaryLabel, '已锁定');
      expect(state.canSubmit, isFalse);
    });

    test('record without local copy is downloadable', () {
      final record = _onlineRecord();
      final state = resolveOnlineRecordDownloadState(
        record: record,
        savedRecords: const [],
      );

      expect(state.kind, OnlineRecordDownloadStateKind.notDownloaded);
      expect(state.action, OnlineRecordDownloadAction.download);
      expect(state.primaryLabel, '下载');
      expect(state.localVersion, isNull);
      expect(state.canSubmit, isTrue);

      final request = OnlineRecordDownloadRequest(
        record: record,
        action: state.action!,
      );
      expect(request.isUpdate, isFalse);
    });

    test('same version local copy is already downloaded', () {
      final state = resolveOnlineRecordDownloadState(
        record: _onlineRecord(version: 2),
        savedRecords: [_savedRecord(remoteVersion: 2)],
      );

      expect(state.kind, OnlineRecordDownloadStateKind.downloaded);
      expect(state.action, isNull);
      expect(state.primaryLabel, '已下载');
      expect(state.description, '已下载 v2');
      expect(state.localVersion, 2);
      expect(state.canSubmit, isFalse);
    });

    test('lower online version is treated as already downloaded', () {
      final state = resolveOnlineRecordDownloadState(
        record: _onlineRecord(version: 1),
        savedRecords: [_savedRecord(remoteVersion: 2)],
      );

      expect(state.kind, OnlineRecordDownloadStateKind.downloaded);
      expect(state.action, isNull);
      expect(state.primaryLabel, '已下载');
      expect(state.description, '已下载 v2');
      expect(state.localVersion, 2);
      expect(state.canSubmit, isFalse);
    });

    test('higher online version is updateable', () {
      final record = _onlineRecord(version: 3);
      final state = resolveOnlineRecordDownloadState(
        record: record,
        savedRecords: [_savedRecord(remoteVersion: 2)],
      );

      expect(state.kind, OnlineRecordDownloadStateKind.updateAvailable);
      expect(state.action, OnlineRecordDownloadAction.update);
      expect(state.primaryLabel, '更新');
      expect(state.description, contains('可更新 v2 -> v3'));
      expect(state.localVersion, 2);
      expect(state.canSubmit, isTrue);

      final request = OnlineRecordDownloadRequest(
        record: record,
        action: state.action!,
      );
      expect(request.isUpdate, isTrue);
    });
  });
}

OnlineRecordSummary _onlineRecord({
  String id = 'rec-001',
  int version = 1,
  bool locked = false,
}) {
  return OnlineRecordSummary(
    id: id,
    categoryId: 'cat-001',
    title: '布局课',
    fileName: 'opening.pfc',
    version: version,
    checksum: 'checksum',
    sizeBytes: 1024,
    accessTier: 'subscription',
    entitlementKey: null,
    locked: locked,
    updatedAt: DateTime(2026),
  );
}

GameRecord _savedRecord({
  String remoteRecordId = 'rec-001',
  int? remoteVersion = 1,
}) {
  return GameRecord(
    id: 'local-001',
    title: '本地棋谱',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
    initialFen: 'startpos',
    rootNodeId: 'root',
    currentNodeId: 'root',
    nodes: const {},
    remoteRecordId: remoteRecordId,
    remoteVersion: remoteVersion,
  );
}
