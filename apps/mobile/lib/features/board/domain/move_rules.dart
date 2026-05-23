import 'piece.dart';
import 'position_state.dart';
import 'position_validator.dart';
import 'square.dart';

class MoveRules {
  const MoveRules._();

  static bool isLegalMove(
    PositionState position,
    BoardSquare from,
    BoardSquare to,
  ) {
    if (!from.isInsideBoard || !to.isInsideBoard || from == to) {
      return false;
    }

    final piece = position.pieceAt(from.file, from.rank);
    if (piece == null) {
      return false;
    }

    final target = position.pieceAt(to.file, to.rank);
    if (target?.color == piece.color) {
      return false;
    }

    final fileDelta = to.file - from.file;
    final rankDelta = to.rank - from.rank;
    final absFileDelta = fileDelta.abs();
    final absRankDelta = rankDelta.abs();

    final hasLegalShape = switch (piece.role) {
      PieceRole.rook => _isRookMove(position, from, to),
      PieceRole.cannon => _isCannonMove(position, from, to, target != null),
      PieceRole.knight => _isKnightMove(position, from, fileDelta, rankDelta),
      PieceRole.king => _isKingMove(
        piece.color,
        to,
        absFileDelta,
        absRankDelta,
      ),
      PieceRole.advisor => _isAdvisorMove(
        piece.color,
        to,
        absFileDelta,
        absRankDelta,
      ),
      PieceRole.bishop => _isBishopMove(
        position,
        piece.color,
        from,
        to,
        absFileDelta,
        absRankDelta,
      ),
      PieceRole.pawn => _isPawnMove(
        piece.color,
        from,
        to,
        fileDelta,
        rankDelta,
      ),
    };

    return hasLegalShape && !_exposesFacingKings(position, from, to, piece);
  }

  static bool _isRookMove(
    PositionState position,
    BoardSquare from,
    BoardSquare to,
  ) {
    return _isStraight(from, to) &&
        _countPiecesBetween(position, from, to) == 0;
  }

  static bool _isCannonMove(
    PositionState position,
    BoardSquare from,
    BoardSquare to,
    bool isCapture,
  ) {
    if (!_isStraight(from, to)) {
      return false;
    }

    final screenCount = _countPiecesBetween(position, from, to);
    return isCapture ? screenCount == 1 : screenCount == 0;
  }

  static bool _isKnightMove(
    PositionState position,
    BoardSquare from,
    int fileDelta,
    int rankDelta,
  ) {
    final absFileDelta = fileDelta.abs();
    final absRankDelta = rankDelta.abs();
    if (!((absFileDelta == 1 && absRankDelta == 2) ||
        (absFileDelta == 2 && absRankDelta == 1))) {
      return false;
    }

    final legFile = absFileDelta == 2 ? from.file + fileDelta.sign : from.file;
    final legRank = absRankDelta == 2 ? from.rank + rankDelta.sign : from.rank;
    return position.pieceAt(legFile, legRank) == null;
  }

  static bool _isKingMove(
    PieceColor color,
    BoardSquare to,
    int absFileDelta,
    int absRankDelta,
  ) {
    return _isInsidePalace(color, to) && absFileDelta + absRankDelta == 1;
  }

  static bool _isAdvisorMove(
    PieceColor color,
    BoardSquare to,
    int absFileDelta,
    int absRankDelta,
  ) {
    return _isInsidePalace(color, to) && absFileDelta == 1 && absRankDelta == 1;
  }

  static bool _isBishopMove(
    PositionState position,
    PieceColor color,
    BoardSquare from,
    BoardSquare to,
    int absFileDelta,
    int absRankDelta,
  ) {
    if (absFileDelta != 2 ||
        absRankDelta != 2 ||
        !_isOnOwnRiverSide(color, to)) {
      return false;
    }

    final eyeFile = (from.file + to.file) ~/ 2;
    final eyeRank = (from.rank + to.rank) ~/ 2;
    return position.pieceAt(eyeFile, eyeRank) == null;
  }

  static bool _isPawnMove(
    PieceColor color,
    BoardSquare from,
    BoardSquare to,
    int fileDelta,
    int rankDelta,
  ) {
    final forward = color == PieceColor.red ? -1 : 1;
    if (fileDelta == 0) {
      return rankDelta == forward;
    }

    return rankDelta == 0 &&
        fileDelta.abs() == 1 &&
        _hasCrossedRiver(color, from);
  }

  static bool _isStraight(BoardSquare from, BoardSquare to) {
    return from.file == to.file || from.rank == to.rank;
  }

  static int _countPiecesBetween(
    PositionState position,
    BoardSquare from,
    BoardSquare to,
  ) {
    if (!_isStraight(from, to)) {
      return -1;
    }

    final fileStep = (to.file - from.file).sign;
    final rankStep = (to.rank - from.rank).sign;
    var file = from.file + fileStep;
    var rank = from.rank + rankStep;
    var count = 0;

    while (file != to.file || rank != to.rank) {
      if (position.pieceAt(file, rank) != null) {
        count += 1;
      }
      file += fileStep;
      rank += rankStep;
    }

    return count;
  }

  static bool _isInsidePalace(PieceColor color, BoardSquare square) {
    final isPalaceFile = square.file >= 3 && square.file <= 5;
    final isPalaceRank = switch (color) {
      PieceColor.red => square.rank >= 7 && square.rank <= 9,
      PieceColor.black => square.rank >= 0 && square.rank <= 2,
    };
    return isPalaceFile && isPalaceRank;
  }

  static bool _isOnOwnRiverSide(PieceColor color, BoardSquare square) {
    return switch (color) {
      PieceColor.red => square.rank >= 5,
      PieceColor.black => square.rank <= 4,
    };
  }

  static bool _hasCrossedRiver(PieceColor color, BoardSquare square) {
    return switch (color) {
      PieceColor.red => square.rank <= 4,
      PieceColor.black => square.rank >= 5,
    };
  }

  static bool _exposesFacingKings(
    PositionState position,
    BoardSquare from,
    BoardSquare to,
    Piece piece,
  ) {
    final board = [for (final rank in position.board) List<Piece?>.of(rank)];
    board[from.rank][from.file] = null;
    board[to.rank][to.file] = piece;

    final afterMove = PositionState(
      board: board,
      sideToMove: position.sideToMove,
      mode: position.mode,
    );
    return PositionValidator.validate(
      afterMove,
    ).errors.contains('facing_kings');
  }
}
