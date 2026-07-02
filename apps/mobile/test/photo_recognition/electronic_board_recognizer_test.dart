import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/electronic_board_recognizer.dart';

void main() {
  group('ElectronicBoardRecognizer', () {
    test('recognizes a screenshot with black pieces at the top', () {
      final bytes = _syntheticTencentScreenshot(redAtTop: false);

      final result = const ElectronicBoardRecognizer().recognize(bytes);

      expect(result.detectedPieceCount, 32);
      expect(
        FenCodec.write(result.position),
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      );
    });

    test('normalizes a flipped screenshot with red pieces at the top', () {
      final bytes = _syntheticTencentScreenshot(redAtTop: true);

      final result = const ElectronicBoardRecognizer().recognize(bytes);

      expect(result.detectedPieceCount, 32);
      expect(
        FenCodec.write(result.position),
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      );
    });
  });
}

Uint8List _syntheticTencentScreenshot({required bool redAtTop}) {
  final image = img.Image(width: 1080, height: 1900);
  img.fill(image, color: img.ColorRgb8(68, 42, 24));

  const boardLeft = 20;
  const boardTop = 360;
  const boardWidth = 1040;
  const boardHeight = 1156;
  img.fillRect(
    image,
    x1: boardLeft,
    y1: boardTop,
    x2: boardLeft + boardWidth - 1,
    y2: boardTop + boardHeight - 1,
    color: img.ColorRgb8(214, 166, 101),
  );

  final gridLeft = boardLeft + boardWidth * 0.06;
  final gridTop = boardTop + boardHeight * 0.06;
  final gridWidth = boardWidth * 0.88;
  final gridHeight = boardHeight * 0.88;
  for (var file = 0; file < 9; file += 1) {
    final x = (gridLeft + gridWidth * file / 8).round();
    img.drawLine(
      image,
      x1: x,
      y1: gridTop.round(),
      x2: x,
      y2: (gridTop + gridHeight).round(),
      color: img.ColorRgb8(116, 84, 54),
      thickness: 2,
    );
  }
  for (var rank = 0; rank < 10; rank += 1) {
    final y = (gridTop + gridHeight * rank / 9).round();
    img.drawLine(
      image,
      x1: gridLeft.round(),
      y1: y,
      x2: (gridLeft + gridWidth).round(),
      y2: y,
      color: img.ColorRgb8(116, 84, 54),
      thickness: 2,
    );
  }

  for (var rank = 0; rank < 10; rank += 1) {
    for (var file = 0; file < 9; file += 1) {
      final piece = _startingPieceAt(file, rank);
      if (piece == null) {
        continue;
      }
      final displayFile = redAtTop ? 8 - file : file;
      final displayRank = redAtTop ? 9 - rank : rank;
      final x = (gridLeft + gridWidth * displayFile / 8).round();
      final y = (gridTop + gridHeight * displayRank / 9).round();
      _drawSyntheticPiece(image, x: x, y: y, piece: piece);
    }
  }

  return Uint8List.fromList(img.encodeJpg(image, quality: 92));
}

Piece? _startingPieceAt(int file, int rank) {
  const backRank = [
    PieceRole.rook,
    PieceRole.knight,
    PieceRole.bishop,
    PieceRole.advisor,
    PieceRole.king,
    PieceRole.advisor,
    PieceRole.bishop,
    PieceRole.knight,
    PieceRole.rook,
  ];
  if (rank == 0) {
    return Piece(PieceColor.black, backRank[file]);
  }
  if (rank == 9) {
    return Piece(PieceColor.red, backRank[file]);
  }
  if (rank == 2 && (file == 1 || file == 7)) {
    return const Piece(PieceColor.black, PieceRole.cannon);
  }
  if (rank == 7 && (file == 1 || file == 7)) {
    return const Piece(PieceColor.red, PieceRole.cannon);
  }
  if (rank == 3 && file.isEven) {
    return const Piece(PieceColor.black, PieceRole.pawn);
  }
  if (rank == 6 && file.isEven) {
    return const Piece(PieceColor.red, PieceRole.pawn);
  }
  return null;
}

void _drawSyntheticPiece(
  img.Image image, {
  required int x,
  required int y,
  required Piece piece,
}) {
  const radius = 42;
  final isRed = piece.color == PieceColor.red;
  img.fillCircle(
    image,
    x: x,
    y: y,
    radius: radius + 4,
    color: img.ColorRgb8(64, 49, 39),
  );
  img.fillCircle(
    image,
    x: x,
    y: y,
    radius: radius,
    color: isRed ? img.ColorRgb8(232, 229, 214) : img.ColorRgb8(46, 50, 50),
  );
  final stroke = isRed
      ? img.ColorRgb8(178, 43, 40)
      : img.ColorRgb8(224, 225, 216);
  final left = x - 22;
  final right = x + 22;
  final top = y - 22;
  final bottom = y + 22;
  switch (piece.role) {
    case PieceRole.rook:
      _line(image, x, top, x, bottom, stroke);
      _line(image, left, top, right, top, stroke);
      _line(image, left, bottom, right, bottom, stroke);
      break;
    case PieceRole.knight:
      _line(image, left, y, right, y, stroke);
      _line(image, right, top, right, bottom, stroke);
      break;
    case PieceRole.bishop:
      _line(image, left, top, right, bottom, stroke);
      _line(image, right, top, left, bottom, stroke);
      break;
    case PieceRole.advisor:
      _line(image, x, top, x, bottom, stroke);
      _line(image, left, y, right, y, stroke);
      _line(image, left, top, right, bottom, stroke);
      break;
    case PieceRole.king:
      _line(image, x, top, x, bottom, stroke);
      _line(image, left, y, right, y, stroke);
      break;
    case PieceRole.cannon:
      _line(image, left, top, right, top, stroke);
      _line(image, right, top, right, bottom, stroke);
      _line(image, right, bottom, left, bottom, stroke);
      _line(image, left, bottom, left, top, stroke);
      break;
    case PieceRole.pawn:
      img.fillCircle(image, x: x, y: y, radius: 14, color: stroke);
      break;
  }
}

void _line(img.Image image, int x1, int y1, int x2, int y2, img.Color color) {
  img.drawLine(
    image,
    x1: x1,
    y1: y1,
    x2: x2,
    y2: y2,
    color: color,
    thickness: 7,
  );
}
