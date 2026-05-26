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

enum EngineDifficultyType {
  fixedMoveTimeOrDepth,
  maxMoveTime,
  gameTimePlaceholder,
  scoreTimePlaceholder,
}

class EnginePlaySettings {
  const EnginePlaySettings({
    this.moveDelay = Duration.zero,
    this.minimumMoveDelay = const Duration(seconds: 1),
    this.difficultyType = EngineDifficultyType.maxMoveTime,
    this.maxMoveTime = const Duration(seconds: 10),
    this.useOpeningMoveTime = false,
    this.openingMoveCount = 5,
    this.openingMoveTime = const Duration(seconds: 15),
    this.useLateMoveTime = false,
    this.lateMoveAfterMinutes = 6,
    this.lateMoveTime = const Duration(milliseconds: 500),
    this.backgroundThinking = true,
    this.backgroundThinkingAfterBookOnly = true,
    this.engineStartupWait = const Duration(seconds: 20),
    this.difficulty = EngineDifficultyPreset.fullStrength,
    this.handicap = EngineHandicapPreset.none,
    this.undoPolicy = EngineUndoPolicy.unrestricted,
  });

  const EnginePlaySettings.defaults()
    : moveDelay = Duration.zero,
      minimumMoveDelay = const Duration(seconds: 1),
      difficultyType = EngineDifficultyType.maxMoveTime,
      maxMoveTime = const Duration(seconds: 10),
      useOpeningMoveTime = false,
      openingMoveCount = 5,
      openingMoveTime = const Duration(seconds: 15),
      useLateMoveTime = false,
      lateMoveAfterMinutes = 6,
      lateMoveTime = const Duration(milliseconds: 500),
      backgroundThinking = true,
      backgroundThinkingAfterBookOnly = true,
      engineStartupWait = const Duration(seconds: 20),
      difficulty = EngineDifficultyPreset.fullStrength,
      handicap = EngineHandicapPreset.none,
      undoPolicy = EngineUndoPolicy.unrestricted;

  factory EnginePlaySettings.fromJson(Map<String, dynamic> json) {
    const defaults = EnginePlaySettings.defaults();
    return EnginePlaySettings(
      moveDelay: _durationMsField(json, 'moveDelayMs', defaults.moveDelay),
      minimumMoveDelay: _durationMsField(
        json,
        'minimumMoveDelayMs',
        defaults.minimumMoveDelay,
      ),
      difficultyType: _difficultyTypeField(
        json,
        'difficultyType',
        defaults.difficultyType,
      ),
      maxMoveTime: _durationMsField(
        json,
        'maxMoveTimeMs',
        defaults.maxMoveTime,
      ),
      useOpeningMoveTime: _boolField(
        json,
        'useOpeningMoveTime',
        defaults.useOpeningMoveTime,
      ),
      openingMoveCount: _positiveIntField(
        json,
        'openingMoveCount',
        defaults.openingMoveCount,
      ),
      openingMoveTime: _durationMsField(
        json,
        'openingMoveTimeMs',
        defaults.openingMoveTime,
      ),
      useLateMoveTime: _boolField(
        json,
        'useLateMoveTime',
        defaults.useLateMoveTime,
      ),
      lateMoveAfterMinutes: _positiveIntField(
        json,
        'lateMoveAfterMinutes',
        defaults.lateMoveAfterMinutes,
      ),
      lateMoveTime: _durationMsField(
        json,
        'lateMoveTimeMs',
        defaults.lateMoveTime,
      ),
      backgroundThinking: _boolField(
        json,
        'backgroundThinking',
        defaults.backgroundThinking,
      ),
      backgroundThinkingAfterBookOnly: _boolField(
        json,
        'backgroundThinkingAfterBookOnly',
        defaults.backgroundThinkingAfterBookOnly,
      ),
      engineStartupWait: _durationMsField(
        json,
        'engineStartupWaitMs',
        defaults.engineStartupWait,
      ),
    );
  }

  final Duration moveDelay;
  final Duration minimumMoveDelay;
  final EngineDifficultyType difficultyType;
  final Duration maxMoveTime;
  final bool useOpeningMoveTime;
  final int openingMoveCount;
  final Duration openingMoveTime;
  final bool useLateMoveTime;
  final int lateMoveAfterMinutes;
  final Duration lateMoveTime;
  final bool backgroundThinking;
  final bool backgroundThinkingAfterBookOnly;
  final Duration engineStartupWait;
  final EngineDifficultyPreset difficulty;
  final EngineHandicapPreset handicap;
  final EngineUndoPolicy undoPolicy;

  Map<String, dynamic> toJson() {
    return {
      'moveDelayMs': moveDelay.inMilliseconds,
      'minimumMoveDelayMs': minimumMoveDelay.inMilliseconds,
      'difficultyType': difficultyType.name,
      'maxMoveTimeMs': maxMoveTime.inMilliseconds,
      'useOpeningMoveTime': useOpeningMoveTime,
      'openingMoveCount': openingMoveCount,
      'openingMoveTimeMs': openingMoveTime.inMilliseconds,
      'useLateMoveTime': useLateMoveTime,
      'lateMoveAfterMinutes': lateMoveAfterMinutes,
      'lateMoveTimeMs': lateMoveTime.inMilliseconds,
      'backgroundThinking': backgroundThinking,
      'backgroundThinkingAfterBookOnly': backgroundThinkingAfterBookOnly,
      'engineStartupWaitMs': engineStartupWait.inMilliseconds,
    };
  }

  EnginePlaySettings copyWith({
    Duration? moveDelay,
    Duration? minimumMoveDelay,
    EngineDifficultyType? difficultyType,
    Duration? maxMoveTime,
    bool? useOpeningMoveTime,
    int? openingMoveCount,
    Duration? openingMoveTime,
    bool? useLateMoveTime,
    int? lateMoveAfterMinutes,
    Duration? lateMoveTime,
    bool? backgroundThinking,
    bool? backgroundThinkingAfterBookOnly,
    Duration? engineStartupWait,
  }) {
    return EnginePlaySettings(
      moveDelay: moveDelay ?? this.moveDelay,
      minimumMoveDelay: minimumMoveDelay ?? this.minimumMoveDelay,
      difficultyType: difficultyType ?? this.difficultyType,
      maxMoveTime: maxMoveTime ?? this.maxMoveTime,
      useOpeningMoveTime: useOpeningMoveTime ?? this.useOpeningMoveTime,
      openingMoveCount: openingMoveCount ?? this.openingMoveCount,
      openingMoveTime: openingMoveTime ?? this.openingMoveTime,
      useLateMoveTime: useLateMoveTime ?? this.useLateMoveTime,
      lateMoveAfterMinutes: lateMoveAfterMinutes ?? this.lateMoveAfterMinutes,
      lateMoveTime: lateMoveTime ?? this.lateMoveTime,
      backgroundThinking: backgroundThinking ?? this.backgroundThinking,
      backgroundThinkingAfterBookOnly:
          backgroundThinkingAfterBookOnly ??
          this.backgroundThinkingAfterBookOnly,
      engineStartupWait: engineStartupWait ?? this.engineStartupWait,
      difficulty: difficulty,
      handicap: handicap,
      undoPolicy: undoPolicy,
    );
  }
}

Duration _durationMsField(
  Map<String, dynamic> json,
  String key,
  Duration fallback,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is int && value >= 0) {
    return Duration(milliseconds: value);
  }
  throw FormatException('Expected non-negative integer field "$key"');
}

int _positiveIntField(Map<String, dynamic> json, String key, int fallback) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is int && value > 0) {
    return value;
  }
  throw FormatException('Expected positive integer field "$key"');
}

bool _boolField(Map<String, dynamic> json, String key, bool fallback) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected boolean field "$key"');
}

EngineDifficultyType _difficultyTypeField(
  Map<String, dynamic> json,
  String key,
  EngineDifficultyType fallback,
) {
  final value = json[key];
  if (value == null) {
    return fallback;
  }
  if (value is String) {
    for (final type in EngineDifficultyType.values) {
      if (type.name == value) {
        return type;
      }
    }
  }
  throw FormatException('Expected difficulty type field "$key"');
}
