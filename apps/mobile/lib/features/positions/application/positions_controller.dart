import 'package:flutter/foundation.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/positions/domain/saved_position.dart';

class PositionsController extends ChangeNotifier {
  PositionsController(this._store);

  static const maxPositions = 20;

  final LocalStore _store;
  List<SavedPosition> _positions = const [];
  bool _loaded = false;

  List<SavedPosition> get positions =>
      List<SavedPosition>.unmodifiable(_positions);

  Future<void> load() async {
    _loadFromStore();
    notifyListeners();
  }

  Future<void> saveFen(String fen) async {
    if (!_loaded) {
      _loadFromStore();
    }

    final fens = [
      fen,
      ..._positions
          .map((position) => position.fen)
          .where((savedFen) => savedFen != fen),
    ].take(maxPositions).toList(growable: false);

    await _store.savePositionFens(fens);
    _positions = fens
        .map((savedFen) => SavedPosition(fen: savedFen))
        .toList(growable: false);
    notifyListeners();
  }

  void _loadFromStore() {
    _positions = _store
        .loadPositionFens()
        .map((fen) => SavedPosition(fen: fen))
        .toList(growable: false);
    _loaded = true;
  }
}
