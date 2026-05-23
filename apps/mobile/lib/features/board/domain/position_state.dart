import 'piece.dart';
import 'square.dart';

enum PositionMode { normal }

class PositionState {
  PositionState({
    required List<List<Piece?>> board,
    required this.sideToMove,
    this.mode = PositionMode.normal,
  }) : board = _copyBoard(board) {
    _validateBoard(this.board);
  }

  PositionState.empty({
    required this.sideToMove,
    this.mode = PositionMode.normal,
  }) : board = List.generate(
         BoardSquare.rankCount,
         (_) => List<Piece?>.filled(BoardSquare.fileCount, null),
       );

  final List<List<Piece?>> board;
  final PieceColor sideToMove;
  final PositionMode mode;

  Piece? pieceAt(int file, int rank) {
    final square = BoardSquare(file: file, rank: rank);
    if (!square.isInsideBoard) {
      return null;
    }
    return board[rank][file];
  }

  PositionState copyWith({
    List<List<Piece?>>? board,
    PieceColor? sideToMove,
    PositionMode? mode,
  }) {
    return PositionState(
      board: board ?? this.board,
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
