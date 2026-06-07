import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
import 'package:pikafish_mobile/features/game_record/domain/record_collection.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pfc_records_');
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('saves and loads a saved record', () async {
    final repository = GameRecordRepository(root);
    final record = GameRecordTree.initial(
      FenCodec.parse(startFen),
    ).addMove('h2e2').record;

    await repository.saveSaved(record);

    final records = await repository.loadSaved();
    expect(records, hasLength(1));
    expect(records.single.id, record.id);
  });

  test('keeps only the newest 50 history records', () async {
    final repository = GameRecordRepository(root);

    for (var index = 0; index < 55; index += 1) {
      final record = GameRecordTree.initial(
        FenCodec.parse(startFen),
      ).addMove('h2e2').rename('对战 $index').record;
      await repository.saveHistory(record);
    }

    final history = await repository.loadHistory();
    expect(history, hasLength(50));
    expect(history.first.title, '对战 54');
    expect(history.last.title, '对战 5');
  });

  test('renames and deletes records inside one collection', () async {
    final repository = GameRecordRepository(root);
    final record = GameRecordTree.initial(
      FenCodec.parse(startFen),
    ).addMove('h2e2').record;

    await repository.saveSaved(record);
    await repository.rename(
      collection: RecordCollection.saved,
      id: record.id,
      title: '新名字',
    );

    expect((await repository.loadSaved()).single.title, '新名字');

    await repository.delete(collection: RecordCollection.saved, id: record.id);

    expect(await repository.loadSaved(), isEmpty);
  });
}
