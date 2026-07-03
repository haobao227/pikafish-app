import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/domain/piece.dart';
import 'package:pikafish_mobile/features/board/domain/square.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/electronic_board_recognizer.dart';
import 'package:pikafish_mobile/features/photo_recognition/domain/piece_classifier.dart';

void main() {
  group('ElectronicBoardRecognizer', () {
    test('recognizes a screenshot with black pieces at the top', () async {
      final bytes = _syntheticTencentScreenshot(redAtTop: false);

      final result = await const ElectronicBoardRecognizer().recognize(bytes);

      expect(result.detectedPieceCount, 32);
      expect(
        FenCodec.write(result.position),
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      );
    });

    test(
      'normalizes a flipped screenshot with red pieces at the top',
      () async {
        final bytes = _syntheticTencentScreenshot(redAtTop: true);

        final result = await const ElectronicBoardRecognizer().recognize(bytes);

        expect(result.detectedPieceCount, 32);
        expect(
          FenCodec.write(result.position),
          'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
        );
      },
    );

    test(
      'classifies a moved cannon when its screenshot center is shifted',
      () async {
        final bytes = _syntheticTencentScreenshot(
          redAtTop: false,
          pieceAt: (file, rank) {
            if (file == 7 && rank == 7) {
              return null;
            }
            if (file == 4 && rank == 7) {
              return const Piece(PieceColor.red, PieceRole.cannon);
            }
            return _startingPieceAt(file, rank);
          },
          offsetFor: (file, rank, piece) {
            if (file == 4 && rank == 7) {
              return const _Point(20, -10);
            }
            return _Point.zero;
          },
        );

        final result = await const ElectronicBoardRecognizer().recognize(bytes);

        expect(result.unresolvedPieceCount, 0);
        expect(
          FenCodec.write(result.position),
          'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR w',
        );
      },
    );

    test('does not count nearby move markings as unresolved pieces', () async {
      final bytes = _syntheticTencentScreenshot(
        redAtTop: false,
        decorate: (image, grid) {
          final x = grid.xForFile(4);
          final y = grid.yForRank(5);
          img.drawLine(
            image,
            x1: x + 10,
            y1: y - 22,
            x2: x + 28,
            y2: y + 18,
            color: img.ColorRgb8(190, 40, 36),
            thickness: 8,
          );
          img.drawLine(
            image,
            x1: x + 15,
            y1: y - 20,
            x2: x + 33,
            y2: y + 16,
            color: img.ColorRgb8(70, 48, 36),
            thickness: 4,
          );
        },
      );

      final result = await const ElectronicBoardRecognizer().recognize(bytes);

      expect(result.unresolvedPieceCount, 0);
      expect(
        FenCodec.write(result.position),
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      );
    });

    test('classifies a moved black piece with an off-center glyph', () async {
      final bytes = _syntheticTencentScreenshot(
        redAtTop: false,
        pieceAt: (file, rank) {
          if (file == 0 && rank == 0) {
            return null;
          }
          if (file == 4 && rank == 1) {
            return const Piece(PieceColor.black, PieceRole.rook);
          }
          return _startingPieceAt(file, rank);
        },
        glyphOffsetFor: (file, rank, piece) {
          if (file == 4 && rank == 1) {
            return const _Point(16, -10);
          }
          return _Point.zero;
        },
      );

      final result = await const ElectronicBoardRecognizer().recognize(bytes);

      expect(result.unresolvedPieceCount, 0);
      expect(
        FenCodec.write(result.position),
        '1nbakabnr/4r4/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      );
    });

    test('uses an injected piece classifier to build the position', () async {
      final classifier = _FixedPieceClassifier(
        const PhotoPieceClassification(
          pieces: [
            RecognizedPhotoPiece(
              square: BoardSquare(4, 0),
              piece: Piece(PieceColor.black, PieceRole.king),
            ),
            RecognizedPhotoPiece(
              square: BoardSquare(4, 9),
              piece: Piece(PieceColor.red, PieceRole.king),
            ),
          ],
          unresolvedCount: 3,
        ),
      );
      final bytes = _syntheticTencentScreenshot(redAtTop: false);

      final result = await ElectronicBoardRecognizer(
        classifier: classifier,
      ).recognize(bytes);

      expect(classifier.lastInput?.detectedPieces.length, 32);
      expect(classifier.lastInput?.redAtTop, isFalse);
      expect(result.unresolvedPieceCount, 3);
      expect(FenCodec.write(result.position), '4k4/9/9/9/9/9/9/9/9/4K4 w');
    });

    test(
      'passes fixed-size piece patches to the injected async classifier',
      () async {
        final classifier = _FixedPieceClassifier(
          const PhotoPieceClassification(
            pieces: [
              RecognizedPhotoPiece(
                square: BoardSquare(4, 0),
                piece: Piece(PieceColor.black, PieceRole.king),
              ),
            ],
            unresolvedCount: 0,
          ),
        );
        final bytes = _syntheticTencentScreenshot(redAtTop: false);

        final result = await ElectronicBoardRecognizer(
          classifier: classifier,
        ).recognize(bytes);

        final firstPatch = classifier.lastInput!.detectedPieces.first.patch;
        expect(firstPatch.width, 48);
        expect(firstPatch.height, 48);
        expect(firstPatch.rgbBytes.length, 48 * 48 * 3);
        expect(result.detectedPieceCount, 32);
      },
    );
  });
}

Uint8List _syntheticTencentScreenshot({
  required bool redAtTop,
  Piece? Function(int file, int rank)? pieceAt,
  _Point Function(int file, int rank, Piece piece)? offsetFor,
  _Point Function(int file, int rank, Piece piece)? glyphOffsetFor,
  void Function(img.Image image, _SyntheticGrid grid)? decorate,
}) {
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
  final grid = _SyntheticGrid(
    left: gridLeft,
    top: gridTop,
    width: gridWidth,
    height: gridHeight,
  );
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
      final piece = pieceAt != null
          ? pieceAt(file, rank)
          : _startingPieceAt(file, rank);
      if (piece == null) {
        continue;
      }
      final displayFile = redAtTop ? 8 - file : file;
      final displayRank = redAtTop ? 9 - rank : rank;
      final x = (gridLeft + gridWidth * displayFile / 8).round();
      final y = (gridTop + gridHeight * displayRank / 9).round();
      final offset = offsetFor?.call(file, rank, piece) ?? _Point.zero;
      final glyphOffset =
          glyphOffsetFor?.call(file, rank, piece) ?? _Point.zero;
      _drawSyntheticPiece(
        image,
        x: x + offset.x,
        y: y + offset.y,
        piece: piece,
        glyphOffset: glyphOffset,
      );
    }
  }
  decorate?.call(image, grid);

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
  _Point glyphOffset = _Point.zero,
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
  final glyphX = x + glyphOffset.x;
  final glyphY = y + glyphOffset.y;
  final left = glyphX - 22;
  final right = glyphX + 22;
  final top = glyphY - 22;
  final bottom = glyphY + 22;
  switch (piece.role) {
    case PieceRole.rook:
      _line(image, glyphX, top, glyphX, bottom, stroke);
      _line(image, left, top, right, top, stroke);
      _line(image, left, bottom, right, bottom, stroke);
      break;
    case PieceRole.knight:
      _line(image, left, glyphY, right, glyphY, stroke);
      _line(image, right, top, right, bottom, stroke);
      break;
    case PieceRole.bishop:
      _line(image, left, top, right, bottom, stroke);
      _line(image, right, top, left, bottom, stroke);
      break;
    case PieceRole.advisor:
      _line(image, glyphX, top, glyphX, bottom, stroke);
      _line(image, left, glyphY, right, glyphY, stroke);
      _line(image, left, top, right, bottom, stroke);
      break;
    case PieceRole.king:
      _line(image, glyphX, top, glyphX, bottom, stroke);
      _line(image, left, glyphY, right, glyphY, stroke);
      break;
    case PieceRole.cannon:
      _line(image, left, top, right, top, stroke);
      _line(image, right, top, right, bottom, stroke);
      _line(image, right, bottom, left, bottom, stroke);
      _line(image, left, bottom, left, top, stroke);
      break;
    case PieceRole.pawn:
      img.fillCircle(image, x: glyphX, y: glyphY, radius: 14, color: stroke);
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

class _Point {
  const _Point(this.x, this.y);

  static const zero = _Point(0, 0);

  final int x;
  final int y;
}

class _SyntheticGrid {
  const _SyntheticGrid({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;

  int xForFile(int file) => (left + width * file / 8).round();

  int yForRank(int rank) => (top + height * rank / 9).round();
}

class _FixedPieceClassifier extends PieceClassifier {
  _FixedPieceClassifier(this.classification);

  final PhotoPieceClassification classification;
  PhotoPieceClassificationInput? lastInput;

  @override
  Future<PhotoPieceClassification> classify(
    PhotoPieceClassificationInput input,
  ) async {
    lastInput = input;
    return classification;
  }
}
