import '../../board/domain/piece.dart';
import '../../board/domain/position_state.dart';

enum EnginePlaySide {
  red,
  black;

  PieceColor get pieceColor {
    return switch (this) {
      EnginePlaySide.red => PieceColor.red,
      EnginePlaySide.black => PieceColor.black,
    };
  }

  SideToMove get sideToMove {
    return switch (this) {
      EnginePlaySide.red => SideToMove.red,
      EnginePlaySide.black => SideToMove.black,
    };
  }
}

enum EngineDifficultyPreset { fullStrength }

enum EngineHandicapPreset { none }

enum EngineUndoPolicy { unrestricted }

class EnginePlaySettings {
  const EnginePlaySettings({
    this.moveDelay = Duration.zero,
    this.difficulty = EngineDifficultyPreset.fullStrength,
    this.handicap = EngineHandicapPreset.none,
    this.undoPolicy = EngineUndoPolicy.unrestricted,
  });

  const EnginePlaySettings.defaults()
    : moveDelay = Duration.zero,
      difficulty = EngineDifficultyPreset.fullStrength,
      handicap = EngineHandicapPreset.none,
      undoPolicy = EngineUndoPolicy.unrestricted;

  final Duration moveDelay;
  final EngineDifficultyPreset difficulty;
  final EngineHandicapPreset handicap;
  final EngineUndoPolicy undoPolicy;
}
