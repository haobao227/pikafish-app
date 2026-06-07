import '../../board/domain/fen_codec.dart';
import '../../board/domain/piece.dart';
import '../../board/domain/position_state.dart';
import '../../board/domain/square.dart';
import '../../board/domain/uci_move.dart';

const _chineseDigits = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九'];

const _redPieceNames = <PieceRole, String>{
  PieceRole.king: '帅',
  PieceRole.advisor: '仕',
  PieceRole.bishop: '相',
  PieceRole.knight: '马',
  PieceRole.rook: '车',
  PieceRole.cannon: '炮',
  PieceRole.pawn: '兵',
};

const _blackPieceNames = <PieceRole, String>{
  PieceRole.king: '将',
  PieceRole.advisor: '士',
  PieceRole.bishop: '象',
  PieceRole.knight: '马',
  PieceRole.rook: '车',
  PieceRole.cannon: '炮',
  PieceRole.pawn: '卒',
};

List<String> pvToChineseMoves(String fen, List<String> pv) {
  late PositionState position;
  try {
    position = FenCodec.parse(fen);
  } on FormatException {
    return List<String>.of(pv);
  }

  final moves = <String>[];
  for (final moveText in pv) {
    final converted = _moveToChinese(position, moveText);
    if (converted == null) {
      moves.add(moveText);
      continue;
    }

    moves.add(converted.notation);
    position = converted.position;
  }
  return List<String>.unmodifiable(moves);
}

ChineseConvertedMove uciMoveToChinese(PositionState position, String moveText) {
  final converted = _moveToChinese(position, moveText);
  if (converted == null) {
    throw FormatException(
      'Cannot convert UCI move to Chinese notation: $moveText',
    );
  }
  return converted;
}

ChineseConvertedMove? _moveToChinese(PositionState position, String moveText) {
  late UciMove move;
  try {
    move = UciMove.parse(moveText);
  } on FormatException {
    return null;
  }

  final piece = position.pieceAt(move.from.file, move.from.rank);
  if (piece == null) {
    return null;
  }

  final prefix = _movePrefix(position, piece, move.from);
  final action = _moveAction(piece, move.from, move.to);
  final suffix = _moveSuffix(piece, move.from, move.to);

  return ChineseConvertedMove(
    notation: '$prefix$action$suffix',
    move: move,
    position: position.movePiece(move.from, move.to),
  );
}

String _movePrefix(PositionState position, Piece piece, BoardSquare from) {
  final sameFilePieces = _sameRolePiecesOnFile(position, piece, from.file);
  if (sameFilePieces.length >= 2) {
    sameFilePieces.sort((left, right) {
      return piece.color == PieceColor.red
          ? left.rank.compareTo(right.rank)
          : right.rank.compareTo(left.rank);
    });
    final index = sameFilePieces.indexWhere(
      (square) => square.file == from.file && square.rank == from.rank,
    );
    final prefix = _disambiguationPrefix(index, sameFilePieces.length);
    if (prefix != null) {
      return '$prefix${_pieceName(piece)}';
    }
  }

  return '${_pieceName(piece)}${_sideNumber(piece.color, _fileNumber(piece.color, from.file))}';
}

String _moveAction(Piece piece, BoardSquare from, BoardSquare to) {
  if (to.file == from.file || _usesDestinationFile(piece.role)) {
    return _isAdvance(piece.color, from, to) ? '进' : '退';
  }
  return '平';
}

String _moveSuffix(Piece piece, BoardSquare from, BoardSquare to) {
  if (to.file != from.file || _usesDestinationFile(piece.role)) {
    return _sideNumber(piece.color, _fileNumber(piece.color, to.file));
  }
  return _sideNumber(piece.color, (to.rank - from.rank).abs());
}

bool _usesDestinationFile(PieceRole role) {
  return role == PieceRole.knight ||
      role == PieceRole.advisor ||
      role == PieceRole.bishop;
}

bool _isAdvance(PieceColor color, BoardSquare from, BoardSquare to) {
  return color == PieceColor.red ? to.rank < from.rank : to.rank > from.rank;
}

String _pieceName(Piece piece) {
  return piece.color == PieceColor.red
      ? _redPieceNames[piece.role]!
      : _blackPieceNames[piece.role]!;
}

int _fileNumber(PieceColor color, int file) {
  return color == PieceColor.red ? BoardSquare.fileCount - file : file + 1;
}

String _sideNumber(PieceColor color, int value) {
  return color == PieceColor.red ? _chineseDigits[value] : '$value';
}

String? _disambiguationPrefix(int index, int length) {
  if (length == 2) {
    return switch (index) {
      0 => '前',
      1 => '后',
      _ => null,
    };
  }
  if (length == 3) {
    return switch (index) {
      0 => '前',
      1 => '中',
      2 => '后',
      _ => null,
    };
  }
  return null;
}

List<BoardSquare> _sameRolePiecesOnFile(
  PositionState position,
  Piece piece,
  int file,
) {
  final squares = <BoardSquare>[];
  for (var rank = 0; rank < BoardSquare.rankCount; rank += 1) {
    final candidate = position.pieceAt(file, rank);
    if (candidate?.color == piece.color && candidate?.role == piece.role) {
      squares.add(BoardSquare(file, rank));
    }
  }
  return squares;
}

class ChineseConvertedMove {
  const ChineseConvertedMove({
    required this.notation,
    required this.move,
    required this.position,
  });

  final String notation;
  final UciMove move;
  final PositionState position;
}
