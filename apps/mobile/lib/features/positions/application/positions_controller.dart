import 'package:flutter/foundation.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/positions/domain/saved_position.dart';

class PositionsController extends ChangeNotifier {
  PositionsController(this._store);

  static const maxPositions = 20;

  final LocalStore _store;
  List<SavedPosition> _positions = const [];

  List<SavedPosition> get positions =>
      List<SavedPosition>.unmodifiable(_positions);

  Future<void> load() async {
    _positions = _store
        .loadPositionFens()
        .map((fen) => SavedPosition(fen: fen))
        .toList(growable: false);
    notifyListeners();
  }

  Future<void> saveFen(String fen) async {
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
}
