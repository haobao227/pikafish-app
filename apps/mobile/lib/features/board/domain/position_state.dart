import 'piece.dart';
import 'square.dart';

enum SideToMove { red, black }

enum BoardMode { play, edit }

class PositionState {
  PositionState({
    required List<List<Piece?>> board,
    required this.sideToMove,
    this.mode = BoardMode.play,
  }) : _board = _copyBoard(board) {
    _validateBoard(_board);
  }

  PositionState.empty({required this.sideToMove, this.mode = BoardMode.play})
    : _board = List.generate(
        BoardSquare.rankCount,
        (_) => List<Piece?>.filled(BoardSquare.fileCount, null),
      );

  final List<List<Piece?>> _board;
  final SideToMove sideToMove;
  final BoardMode mode;

  List<List<Piece?>> get board {
    return List.unmodifiable([
      for (final rank in _board) List<Piece?>.unmodifiable(rank),
    ]);
  }

  Piece? pieceAt(int file, int rank) {
    final square = BoardSquare(file, rank);
    if (!square.isInsideBoard) {
      return null;
    }
    return _board[rank][file];
  }

  PositionState copyWith({
    List<List<Piece?>>? board,
    SideToMove? sideToMove,
    BoardMode? mode,
  }) {
    return PositionState(
      board: board ?? _board,
      sideToMove: sideToMove ?? this.sideToMove,
      mode: mode ?? this.mode,
    );
  }

  PositionState movePiece(BoardSquare from, BoardSquare to) {
    if (!from.isInsideBoard || !to.isInsideBoard) {
      throw ArgumentError('Move squares must be inside the board');
    }

    final piece = pieceAt(from.file, from.rank);
    if (piece == null) {
      throw ArgumentError.value(from, 'from', 'must contain a piece');
    }

    final nextBoard = _copyBoard(_board);
    nextBoard[from.rank][from.file] = null;
    nextBoard[to.rank][to.file] = piece;

    return PositionState(
      board: nextBoard,
      sideToMove: _opposite(sideToMove),
      mode: mode,
    );
  }

  static List<List<Piece?>> _copyBoard(List<List<Piece?>> board) {
    return [for (final rank in board) List<Piece?>.of(rank)];
  }

  static void _validateBoard(List<List<Piece?>> board) {
    if (board.length != BoardSquare.rankCount) {
      throw ArgumentError.value(board.length, 'board.length', 'must be 10');
    }

    for (final rank in board) {
      if (rank.length != BoardSquare.fileCount) {
        throw ArgumentError.value(rank.length, 'rank.length', 'must be 9');
      }
    }
  }

  static SideToMove _opposite(SideToMove side) {
    return switch (side) {
      SideToMove.red => SideToMove.black,
      SideToMove.black => SideToMove.red,
    };
  }
}
