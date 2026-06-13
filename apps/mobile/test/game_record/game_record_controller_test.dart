import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/application/game_record_controller.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/domain/record_collection.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late Directory root;
  late GameRecordController controller;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pfc_controller_');
    controller = GameRecordController(
      repository: GameRecordRepository(root),
      initialPosition: FenCodec.parse(startFen),
    );
    await controller.load();
  });

  tearDown(() async {
    controller.dispose();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('records moves and exposes navigation flags', () {
    controller.recordMove('h2e2');

    expect(controller.state.currentNode.moveText, '炮二平五');
    expect(controller.state.canGoPrevious, isTrue);
    expect(controller.state.canGoNext, isFalse);

    controller.goPrevious();
    expect(controller.state.canGoNext, isTrue);
  });

  test('saves current record into saved records', () async {
    controller.recordMove('h2e2');

    await controller.saveCurrent();

    expect(controller.state.savedRecords, hasLength(1));
    expect(
      controller.state.savedRecords.single.title,
      controller.state.tree.record.title,
    );
  });

  test('reset saves non-empty record to history and clears board', () async {
    controller.recordMove('h2e2');

    await controller.resetTo(FenCodec.parse(startFen));

    expect(controller.state.historyRecords, hasLength(1));
    expect(controller.state.tree.isEmpty, isTrue);
  });

  test('rename history record does not move it into saved records', () async {
    controller.recordMove('h2e2');
    await controller.resetTo(FenCodec.parse(startFen));
    final id = controller.state.historyRecords.single.id;

    await controller.renameRecord(
      collection: RecordCollection.history,
      id: id,
      title: '重命名历史',
    );

    expect(controller.state.savedRecords, isEmpty);
    expect(controller.state.historyRecords.single.title, '重命名历史');
  });
  test('saves downloaded subscription records into saved records', () async {
    final first = controller.state.tree.record.copyWith(
      title: 'remote v1',
      source: 'subscription',
      remoteRecordId: 'rec-001',
      remoteCategoryId: 'cat-001',
      remoteVersion: 1,
    );
    final second = controller.state.tree.record.copyWith(
      title: 'remote v2',
      source: 'subscription',
      remoteRecordId: 'rec-001',
      remoteCategoryId: 'cat-001',
      remoteVersion: 2,
    );

    await controller.saveDownloadedSubscription(first);
    await controller.saveDownloadedSubscription(second);

    expect(controller.state.savedRecords, hasLength(1));
    expect(controller.state.savedRecords.single.title, 'remote v2');
    expect(controller.state.savedRecords.single.remoteVersion, 2);
  });
}
