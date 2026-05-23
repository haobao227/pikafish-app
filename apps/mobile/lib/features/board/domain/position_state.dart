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
}
