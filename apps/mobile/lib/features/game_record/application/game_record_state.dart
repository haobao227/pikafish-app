import '../../board/domain/position_state.dart';
import '../domain/game_node.dart';
import '../domain/game_record.dart';
import '../domain/game_record_tree.dart';

class GameRecordState {
  const GameRecordState({
    required this.tree,
    required this.savedRecords,
    required this.historyRecords,
    this.errorText,
  });

  final GameRecordTree tree;
  final List<GameRecord> savedRecords;
  final List<GameRecord> historyRecords;
  final String? errorText;

  PositionState get currentPosition => tree.currentPosition;

  GameNode get currentNode => tree.currentNode;

  bool get canGoPrevious => tree.canGoPrevious;

  bool get canGoNext => tree.canGoNext;
}
