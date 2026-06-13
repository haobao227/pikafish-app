import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/game_record.dart';
import '../domain/record_collection.dart';
import 'pfc_codec.dart';

class GameRecordRepository {
  const GameRecordRepository(this.rootDirectory);

  static const maxHistoryRecords = 50;

  final Directory rootDirectory;

  Future<List<GameRecord>> loadSaved() {
    return _loadCollection(RecordCollection.saved);
  }

  Future<List<GameRecord>> loadHistory() {
    return _loadCollection(RecordCollection.history);
  }

  Future<void> saveSaved(GameRecord record) {
    return _saveRecord(RecordCollection.saved, record);
  }

  Future<void> saveDownloadedSubscription(GameRecord record) async {
    final remoteRecordId = record.remoteRecordId;
    if (remoteRecordId == null) {
      await saveSaved(record);
      return;
    }

    final existingRecord = (await loadSaved())
        .where((savedRecord) => savedRecord.remoteRecordId == remoteRecordId)
        .firstOrNull;
    await saveSaved(
      existingRecord == null
          ? record
          : record.copyWith(
              id: existingRecord.id,
              createdAt: existingRecord.createdAt,
            ),
    );
  }

  Future<void> saveHistory(GameRecord record) async {
    await _saveRecord(RecordCollection.history, record);
    await _trimHistory();
  }

  Future<void> rename({
    required RecordCollection collection,
    required String id,
    required String title,
  }) async {
    final file = _recordFile(collection, id);
    final record = PfcCodec.decode(await file.readAsString());
    await _saveRecord(
      collection,
      record.copyWith(title: title, updatedAt: DateTime.now()),
    );
  }

  Future<void> delete({
    required RecordCollection collection,
    required String id,
  }) async {
    final file = _recordFile(collection, id);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<List<GameRecord>> _loadCollection(RecordCollection collection) async {
    final directory = _collectionDirectory(collection);
    if (!await directory.exists()) {
      return const [];
    }

    final records = <GameRecord>[];
    await for (final entity in directory.list()) {
      if (entity is! File || !entity.path.endsWith('.pfc')) {
        continue;
      }
      records.add(PfcCodec.decode(await entity.readAsString()));
    }

    records.sort((left, right) {
      final updatedOrder = right.updatedAt.compareTo(left.updatedAt);
      if (updatedOrder != 0) {
        return updatedOrder;
      }
      return right.id.compareTo(left.id);
    });
    return List.unmodifiable(records);
  }

  Future<void> _saveRecord(
    RecordCollection collection,
    GameRecord record,
  ) async {
    final directory = _collectionDirectory(collection);
    await directory.create(recursive: true);
    await _recordFile(
      collection,
      record.id,
    ).writeAsString(PfcCodec.encode(record));
  }

  Future<void> _trimHistory() async {
    final records = await loadHistory();
    for (final record in records.skip(maxHistoryRecords)) {
      await delete(collection: RecordCollection.history, id: record.id);
    }
  }

  Directory _collectionDirectory(RecordCollection collection) {
    return Directory(
      '${rootDirectory.path}${Platform.pathSeparator}${collection.directoryName}',
    );
  }

  File _recordFile(RecordCollection collection, String id) {
    final directory = _collectionDirectory(collection);
    return File('${directory.path}${Platform.pathSeparator}$id.pfc');
  }
}

Future<Directory> defaultGameRecordRootDirectory() async {
  final documents = await getApplicationDocumentsDirectory();
  return Directory('${documents.path}${Platform.pathSeparator}records');
}
