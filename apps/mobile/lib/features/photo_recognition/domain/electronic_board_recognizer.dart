import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../board/domain/piece.dart';
import '../../board/domain/position_state.dart';
import '../../board/domain/square.dart';
import 'piece_classifier.dart';
import 'rule_based_piece_classifier.dart';

class PhotoRecognitionResult {
  const PhotoRecognitionResult({
    required this.position,
    required this.detectedPieceCount,
    required this.unresolvedPieceCount,
  });

  final PositionState position;
  final int detectedPieceCount;
  final int unresolvedPieceCount;
}

class PhotoRecognitionException implements Exception {
  const PhotoRecognitionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ElectronicBoardRecognizer {
  const ElectronicBoardRecognizer({
    this.classifier = const RuleBasedPieceClassifier(),
  });

  final PieceClassifier classifier;

  Future<PhotoRecognitionResult> recognize(Uint8List bytes) async {
    final image = img.decodeImage(bytes);
    if (image == null) {
      throw const PhotoRecognitionException('无法读取图片');
    }

    final boardRect = _findBoardRect(image);
    final grid = _Grid.fromBoardRect(boardRect);
    final detected = _detectPieces(image, grid);
    if (detected.isEmpty) {
      throw const PhotoRecognitionException('没有识别到棋子');
    }

    final redAtTop = _isRedDisplayedAtTop(detected);
    final classification = await classifier.classify(
      PhotoPieceClassificationInput(
        detectedPieces: detected,
        redAtTop: redAtTop,
      ),
    );
    final board = List.generate(
      BoardSquare.rankCount,
      (_) => List<Piece?>.filled(BoardSquare.fileCount, null),
    );

    for (final recognized in classification.pieces) {
      final square = recognized.square;
      if (!square.isInsideBoard) {
        continue;
      }
      board[square.rank][square.file] = recognized.piece;
    }

    return PhotoRecognitionResult(
      position: PositionState(
        board: board,
        sideToMove: SideToMove.red,
        mode: BoardMode.edit,
      ),
      detectedPieceCount: detected.length,
      unresolvedPieceCount: classification.unresolvedCount,
    );
  }

  _ImageRect _findBoardRect(img.Image image) {
    final rowCounts = List<int>.filled(image.height, 0);
    for (var y = 0; y < image.height; y += 1) {
      var count = 0;
      for (var x = 0; x < image.width; x += 1) {
        if (_isWarmBoardPixel(image.getPixel(x, y))) {
          count += 1;
        }
      }
      rowCounts[y] = count;
    }

    final rowSegments = _segments(
      rowCounts,
      threshold: image.width * 0.12,
      minLength: math.max(160, (image.width * 0.45).round()),
      maxGap: 48,
    );
    final candidates = <_ImageRect>[];
    for (final row in rowSegments) {
      final columnCounts = List<int>.filled(image.width, 0);
      for (var y = row.start; y <= row.end; y += 1) {
        for (var x = 0; x < image.width; x += 1) {
          if (_isWarmBoardPixel(image.getPixel(x, y))) {
            columnCounts[x] += 1;
          }
        }
      }

      final columnSegments = _segments(
        columnCounts,
        threshold: row.length * 0.35,
        minLength: math.max(420, (image.width * 0.45).round()),
        maxGap: 24,
      );
      for (final column in columnSegments) {
        final rect = _ImageRect(
          left: column.start,
          top: row.start,
          right: column.end,
          bottom: row.end,
        );
        final aspect = rect.width / rect.height;
        if (aspect >= 0.75 && aspect <= 1.15) {
          candidates.add(_normalizeBoardRect(rect, image.height));
        }
      }
    }

    if (candidates.isEmpty) {
      throw const PhotoRecognitionException('没有找到电子棋盘区域');
    }
    candidates.sort((a, b) => b.area.compareTo(a.area));
    return candidates.first;
  }

  List<DetectedPhotoPiece> _detectPieces(img.Image image, _Grid grid) {
    final pieces = <DetectedPhotoPiece>[];
    final radius = math.max(12, (grid.cellSize * 0.38).round());
    for (var rank = 0; rank < BoardSquare.rankCount; rank += 1) {
      for (var file = 0; file < BoardSquare.fileCount; file += 1) {
        final centerX = grid.xForFile(file).round();
        final centerY = grid.yForRank(rank).round();
        final sample = _findBestPieceSample(
          image,
          centerX,
          centerY,
          radius,
          grid.cellSize,
        );
        if (sample == null) {
          continue;
        }
        pieces.add(
          DetectedPhotoPiece(
            displayFile: file,
            displayRank: rank,
            color: sample.color,
            isNearMiss: sample.isNearMiss,
            glyph: _glyphMask(
              image,
              sample.centerX,
              sample.centerY,
              radius,
              sample.color,
            ),
            patch: _piecePatch(image, sample.centerX, sample.centerY, radius),
          ),
        );
      }
    }
    return pieces;
  }

  _PieceSample? _findBestPieceSample(
    img.Image image,
    int centerX,
    int centerY,
    int radius,
    double cellSize,
  ) {
    final centerMetrics = _measureSquare(image, centerX, centerY, radius);
    final centerColor = _pieceColorFor(centerMetrics);
    final allowedColors = centerColor == null
        ? _nearMissColorsFor(centerMetrics)
        : <PieceColor>[centerColor];
    if (allowedColors.isEmpty) {
      return null;
    }

    final maxOffset = math.max(4, (cellSize * 0.18).round());
    final step = math.max(4, (cellSize * 0.07).round());
    final bestSamples = <PieceColor, _PieceSample>{};

    for (var dy = -maxOffset; dy <= maxOffset; dy += step) {
      for (var dx = -maxOffset; dx <= maxOffset; dx += step) {
        final x = centerX + dx;
        final y = centerY + dy;
        final metrics = _measureSquare(image, x, y, radius);
        for (final color in allowedColors) {
          if (!_metricsMatchColor(metrics, color)) {
            continue;
          }
          final score = color == PieceColor.black
              ? metrics.darkRatio
              : metrics.redRatio + metrics.darkRatio * 0.15;
          final current = bestSamples[color];
          if (current == null || score > current.score) {
            bestSamples[color] = _PieceSample(
              centerX: x,
              centerY: y,
              color: color,
              score: score,
              isNearMiss: centerColor == null,
            );
          }
        }
      }
    }

    if (centerColor != null) {
      return bestSamples[centerColor];
    }
    return bestSamples[PieceColor.red] ?? bestSamples[PieceColor.black];
  }

  _SquareMetrics _measureSquare(
    img.Image image,
    int centerX,
    int centerY,
    int radius,
  ) {
    var red = 0;
    var dark = 0;
    var total = 0;
    final radiusSquared = radius * radius;
    final x1 = math.max(0, centerX - radius);
    final x2 = math.min(image.width - 1, centerX + radius);
    final y1 = math.max(0, centerY - radius);
    final y2 = math.min(image.height - 1, centerY + radius);
    for (var y = y1; y <= y2; y += 1) {
      final dy = y - centerY;
      for (var x = x1; x <= x2; x += 1) {
        final dx = x - centerX;
        if (dx * dx + dy * dy > radiusSquared) {
          continue;
        }
        final pixel = image.getPixel(x, y);
        final r = pixel.r.toInt();
        final g = pixel.g.toInt();
        final b = pixel.b.toInt();
        final luminance = _luminance(r, g, b);
        if (_isRedStroke(r, g, b)) {
          red += 1;
        }
        if (luminance < 95) {
          dark += 1;
        }
        total += 1;
      }
    }
    if (total == 0) {
      return const _SquareMetrics(redRatio: 0, darkRatio: 0);
    }
    return _SquareMetrics(redRatio: red / total, darkRatio: dark / total);
  }

  PieceColor? _pieceColorFor(_SquareMetrics metrics) {
    if (_metricsMatchColor(metrics, PieceColor.black)) {
      return PieceColor.black;
    }

    if (_metricsMatchColor(metrics, PieceColor.red)) {
      return PieceColor.red;
    }

    return null;
  }

  bool _metricsMatchColor(_SquareMetrics metrics, PieceColor color) {
    if (color == PieceColor.black) {
      return metrics.darkRatio >= 0.22 &&
          metrics.darkRatio > metrics.redRatio * 2.5;
    }
    return metrics.redRatio >= 0.16 ||
        (metrics.redRatio >= 0.10 && metrics.darkRatio >= 0.05);
  }

  List<PieceColor> _nearMissColorsFor(_SquareMetrics metrics) {
    final colors = <PieceColor>[];
    if (metrics.redRatio >= 0.08 && metrics.darkRatio >= 0.04) {
      colors.add(PieceColor.red);
    }
    if (metrics.darkRatio >= 0.14 &&
        metrics.darkRatio > metrics.redRatio * 2.0) {
      colors.add(PieceColor.black);
    }
    return colors;
  }

  PhotoGlyphMask _glyphMask(
    img.Image image,
    int centerX,
    int centerY,
    int radius,
    PieceColor color,
  ) {
    const size = 24;
    final bits = List<bool>.filled(size * size, false);
    final sampleRadius = radius * 0.88;
    final sampleRadiusSquared = sampleRadius * sampleRadius;
    for (var gy = 0; gy < size; gy += 1) {
      for (var gx = 0; gx < size; gx += 1) {
        final offsetX = ((gx + 0.5) / size - 0.5) * radius * 2;
        final offsetY = ((gy + 0.5) / size - 0.5) * radius * 2;
        if (offsetX * offsetX + offsetY * offsetY > sampleRadiusSquared) {
          continue;
        }
        final x = (centerX + offsetX).round().clamp(0, image.width - 1);
        final y = (centerY + offsetY).round().clamp(0, image.height - 1);
        final pixel = image.getPixel(x, y);
        final r = pixel.r.toInt();
        final g = pixel.g.toInt();
        final b = pixel.b.toInt();
        bits[gy * size + gx] = color == PieceColor.red
            ? _isRedStroke(r, g, b)
            : _isBlackPieceGlyph(r, g, b);
      }
    }
    return PhotoGlyphMask(bits, _normalizeGlyphBits(bits, size));
  }

  PhotoPiecePatch _piecePatch(
    img.Image image,
    int centerX,
    int centerY,
    int radius,
  ) {
    const outputSize = PhotoPiecePatch.inputSize;
    final bytes = Uint8List(outputSize * outputSize * 3);
    final sampleRadius = radius * 1.08;
    var byteIndex = 0;
    for (var py = 0; py < outputSize; py += 1) {
      for (var px = 0; px < outputSize; px += 1) {
        final sourceX =
            (centerX + ((px + 0.5) / outputSize - 0.5) * sampleRadius * 2)
                .round()
                .clamp(0, image.width - 1)
                .toInt();
        final sourceY =
            (centerY + ((py + 0.5) / outputSize - 0.5) * sampleRadius * 2)
                .round()
                .clamp(0, image.height - 1)
                .toInt();
        final pixel = image.getPixel(sourceX, sourceY);
        bytes[byteIndex] = pixel.r.toInt().clamp(0, 255).toInt();
        bytes[byteIndex + 1] = pixel.g.toInt().clamp(0, 255).toInt();
        bytes[byteIndex + 2] = pixel.b.toInt().clamp(0, 255).toInt();
        byteIndex += 3;
      }
    }
    return PhotoPiecePatch(
      width: outputSize,
      height: outputSize,
      rgbBytes: bytes,
    );
  }

  bool _isRedDisplayedAtTop(List<DetectedPhotoPiece> pieces) {
    var topRed = 0;
    var topBlack = 0;
    for (final piece in pieces) {
      if (piece.displayRank > 3) {
        continue;
      }
      if (piece.color == PieceColor.red) {
        topRed += 1;
      } else {
        topBlack += 1;
      }
    }
    return topRed > topBlack;
  }
}

bool _isWarmBoardPixel(img.Pixel pixel) {
  final r = pixel.r.toInt();
  final g = pixel.g.toInt();
  final b = pixel.b.toInt();
  return r > 120 && g > 85 && b > 45 && r - b > 35 && r - g > 8 && g - b > 12;
}

bool _isRedStroke(int r, int g, int b) {
  return r > 145 && g < 125 && b < 125 && r - g > 35;
}

bool _isBlackPieceGlyph(int r, int g, int b) {
  return r > 155 && g > 155 && b > 145;
}

double _luminance(int r, int g, int b) {
  return r * 0.299 + g * 0.587 + b * 0.114;
}

List<bool> _normalizeGlyphBits(List<bool> bits, int size) {
  var minX = size;
  var maxX = -1;
  var minY = size;
  var maxY = -1;
  for (var y = 0; y < size; y += 1) {
    for (var x = 0; x < size; x += 1) {
      if (!bits[y * size + x]) {
        continue;
      }
      minX = math.min(minX, x);
      maxX = math.max(maxX, x);
      minY = math.min(minY, y);
      maxY = math.max(maxY, y);
    }
  }
  if (maxX < minX || maxY < minY) {
    return List<bool>.filled(size * size, false);
  }

  final sourceWidth = maxX - minX + 1;
  final sourceHeight = maxY - minY + 1;
  final normalized = List<bool>.filled(size * size, false);
  for (var y = 0; y < size; y += 1) {
    for (var x = 0; x < size; x += 1) {
      final sourceX = minX + ((x + 0.5) * sourceWidth / size).floor();
      final sourceY = minY + ((y + 0.5) * sourceHeight / size).floor();
      normalized[y * size + x] =
          bits[sourceY.clamp(0, size - 1) * size + sourceX.clamp(0, size - 1)];
    }
  }
  return normalized;
}

_ImageRect _normalizeBoardRect(_ImageRect rect, int imageHeight) {
  final targetHeight = (rect.width * 10 / 9).round();
  if (rect.height >= targetHeight * 0.94) {
    return rect;
  }
  final centerY = (rect.top + rect.bottom) / 2;
  final top = math.max(0, (centerY - targetHeight / 2).round());
  final bottom = math.min(
    imageHeight - 1,
    (centerY + targetHeight / 2).round(),
  );
  return _ImageRect(
    left: rect.left,
    top: top,
    right: rect.right,
    bottom: bottom,
  );
}

List<_Segment> _segments(
  List<int> values, {
  required double threshold,
  required int minLength,
  int maxGap = 0,
}) {
  final result = <_Segment>[];
  int? start;
  var lastHit = -1;
  var gap = 0;
  for (var index = 0; index < values.length; index += 1) {
    if (values[index] >= threshold) {
      start ??= index;
      lastHit = index;
      gap = 0;
      continue;
    }

    if (start == null) {
      continue;
    }

    gap += 1;
    final isLast = index == values.length - 1;
    if (gap > maxGap || isLast) {
      final end = lastHit;
      if (end - start + 1 >= minLength) {
        result.add(_Segment(start, end));
      }
      start = null;
      lastHit = -1;
      gap = 0;
    }
  }
  return result;
}

class _Grid {
  const _Grid({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  factory _Grid.fromBoardRect(_ImageRect rect) {
    return _Grid(
      left: rect.left + rect.width * 0.06,
      top: rect.top + rect.height * 0.06,
      width: rect.width * 0.88,
      height: rect.height * 0.88,
    );
  }

  final double left;
  final double top;
  final double width;
  final double height;

  double get cellSize {
    return math.min(width / 8, height / 9);
  }

  double xForFile(int file) => left + width * file / 8;

  double yForRank(int rank) => top + height * rank / 9;
}

class _ImageRect {
  const _ImageRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final int left;
  final int top;
  final int right;
  final int bottom;

  int get width => right - left + 1;

  int get height => bottom - top + 1;

  int get area => width * height;
}

class _Segment {
  const _Segment(this.start, this.end);

  final int start;
  final int end;

  int get length => end - start + 1;
}

class _SquareMetrics {
  const _SquareMetrics({required this.redRatio, required this.darkRatio});

  final double redRatio;
  final double darkRatio;
}

class _PieceSample {
  const _PieceSample({
    required this.centerX,
    required this.centerY,
    required this.color,
    required this.score,
    required this.isNearMiss,
  });

  final int centerX;
  final int centerY;
  final PieceColor color;
  final double score;
  final bool isNearMiss;
}
