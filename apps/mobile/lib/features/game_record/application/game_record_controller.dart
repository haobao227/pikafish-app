import 'package:flutter/foundation.dart';

import '../../board/domain/position_state.dart';
import '../data/game_record_repository.dart';
import '../domain/game_record.dart';
import '../domain/game_record_tree.dart';
import '../domain/record_collection.dart';
import 'game_record_state.dart';

class GameRecordController extends ChangeNotifier {
  GameRecordController({
    required GameRecordRepository repository,
    required PositionState initialPosition,
  }) : _repository = repository,
       _state = GameRecordState(
         tree: GameRecordTree.initial(initialPosition),
         savedRecords: const [],
         historyRecords: const [],
       );

  final GameRecordRepository _repository;

  GameRecordState _state;

  GameRecordState get state => _state;

  Future<void> load() async {
    await _reloadCollections();
    notifyListeners();
  }

  void recordMove(String uci) {
    _setTree(_state.tree.addMove(uci));
  }

  void goPrevious() {
    _setTree(_state.tree.goPrevious());
  }

  void goNext() {
    _setTree(_state.tree.goNext());
  }

  void goFirst() {
    _setTree(_state.tree.goFirst());
  }

  void goLast() {
    _setTree(_state.tree.goLast());
  }

  void goToNode(String nodeId) {
    _setTree(_state.tree.goToNode(nodeId));
  }

  void updateComment(String comment) {
    _setTree(_state.tree.updateComment(comment));
  }

  void replaceCurrent(GameRecord record) {
    _setTree(GameRecordTree(record));
  }

  Future<void> resetTo(PositionState position) async {
    final previousTree = _state.tree;
    _state = GameRecordState(
      tree: GameRecordTree.initial(position),
      savedRecords: _state.savedRecords,
      historyRecords: _state.historyRecords,
    );
    notifyListeners();

    if (!previousTree.isEmpty) {
      await _repository.saveHistory(previousTree.record);
    }
    await _reloadCollections();
    notifyListeners();
  }

  Future<void> saveCurrent() async {
    await _repository.saveSaved(_state.tree.record);
    await _reloadCollections();
    notifyListeners();
  }

  Future<void> saveDownloadedSubscription(GameRecord record) async {
    await _repository.saveDownloadedSubscription(record);
    await _reloadCollections();
    notifyListeners();
  }

  Future<void> renameRecord({
    required RecordCollection collection,
    required String id,
    required String title,
  }) async {
    await _repository.rename(collection: collection, id: id, title: title);
    await _reloadCollections();
    notifyListeners();
  }

  Future<void> deleteRecord({
    required RecordCollection collection,
    required String id,
  }) async {
    await _repository.delete(collection: collection, id: id);
    await _reloadCollections();
    notifyListeners();
  }

  Future<void> loadRecord({
    required RecordCollection collection,
    required String id,
  }) async {
    final records = switch (collection) {
      RecordCollection.saved => _state.savedRecords,
      RecordCollection.history => _state.historyRecords,
    };
    final record = records.where((record) => record.id == id).firstOrNull;
    if (record == null) {
      throw StateError('Missing game record: $id');
    }
    replaceCurrent(record);
  }

  void _setTree(GameRecordTree tree) {
    _state = GameRecordState(
      tree: tree,
      savedRecords: _state.savedRecords,
      historyRecords: _state.historyRecords,
    );
    notifyListeners();
  }

  Future<void> _reloadCollections() async {
    _state = GameRecordState(
      tree: _state.tree,
      savedRecords: await _repository.loadSaved(),
      historyRecords: await _repository.loadHistory(),
    );
  }
}
