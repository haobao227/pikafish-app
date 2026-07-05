import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../../board/domain/board_theme.dart';
import '../../board/domain/fen_codec.dart';
import '../../board/domain/piece.dart';
import '../../board/domain/position_state.dart';
import '../../board/domain/square.dart';
import '../domain/game_node.dart';
import '../domain/game_record.dart';

class GameAnimationExportResult {
  const GameAnimationExportResult({
    required this.filePath,
    required this.galleryUri,
    required this.frameCount,
  });

  final String filePath;
  final String? galleryUri;
  final int frameCount;
}

class GameAnimationGif {
  const GameAnimationGif({required this.bytes, required this.frameCount});

  final Uint8List bytes;
  final int frameCount;
}

class GameAnimationExportException implements Exception {
  const GameAnimationExportException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class GameAnimationExporter {
  Future<GameAnimationExportResult> export({
    required GameRecord record,
    required String currentNodeId,
    required String boardThemeId,
    required bool flipped,
  });
}

class GifGameAnimationExporter implements GameAnimationExporter {
  const GifGameAnimationExporter({
    GameAnimationGifRenderer renderer = const GameAnimationGifRenderer(),
    GameAnimationGallerySaver saver =
        const MethodChannelGameAnimationGallerySaver(),
  }) : _renderer = renderer,
       _saver = saver;

  final GameAnimationGifRenderer _renderer;
  final GameAnimationGallerySaver _saver;

  @override
  Future<GameAnimationExportResult> export({
    required GameRecord record,
    required String currentNodeId,
    required String boardThemeId,
    required bool flipped,
  }) async {
    final animation = await _renderer.render(
      record: record,
      currentNodeId: currentNodeId,
      boardThemeId: boardThemeId,
      flipped: flipped,
    );
    final directory = await getTemporaryDirectory();
    final displayName = _displayName(DateTime.now());
    final file = File('${directory.path}${Platform.pathSeparator}$displayName');
    await file.writeAsBytes(animation.bytes, flush: true);
    final galleryUri = await _saver.saveGif(
      filePath: file.path,
      displayName: displayName,
    );
    return GameAnimationExportResult(
      filePath: file.path,
      galleryUri: galleryUri,
      frameCount: animation.frameCount,
    );
  }

  static String _displayName(DateTime now) {
    final date =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    final time =
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    return 'pikafish_$date$time.gif';
  }
}

class GameAnimationGifRenderer {
  const GameAnimationGifRenderer({
    AssetBundle? assetBundle,
    this.frameDurationMs = 700,
    this.lastFrameDurationMs = 1200,
  }) : _assetBundle = assetBundle;

  final AssetBundle? _assetBundle;
  final int frameDurationMs;
  final int lastFrameDurationMs;

  Future<GameAnimationGif> render({
    required GameRecord record,
    required String currentNodeId,
    required String boardThemeId,
    required bool flipped,
  }) async {
    final nodes = _currentPath(record: record, currentNodeId: currentNodeId);
    if (nodes.isEmpty) {
      throw const GameAnimationExportException('没有可导出的局面');
    }

    final theme = boardThemeById(boardThemeId);
    final assetBundle = _assetBundle ?? rootBundle;
    final boardImage = await _loadImage(assetBundle, boardAssetPath(theme.id));
    final pieces = <String, img.Image>{};
    final markerImage = await _loadImage(
      assetBundle,
      lastMoveMaskAssetPath(theme.id),
    );

    final frames = <img.Image>[];
    for (final node in nodes) {
      final position = FenCodec.parse(node.afterFen);
      final frame = await _renderFrame(
        boardImage: boardImage,
        markerImage: markerImage,
        pieces: pieces,
        assetBundle: assetBundle,
        position: position,
        node: node,
        theme: theme,
        flipped: flipped,
      );
      frame.frameDuration = node == nodes.last
          ? lastFrameDurationMs
          : frameDurationMs;
      frames.add(frame);
    }

    final animation = frames.first;
    animation.loopCount = 0;
    for (final frame in frames.skip(1)) {
      animation.addFrame(frame);
    }

    return GameAnimationGif(
      bytes: img.encodeGif(animation, samplingFactor: 12),
      frameCount: frames.length,
    );
  }

  Future<img.Image> _renderFrame({
    required img.Image boardImage,
    required img.Image markerImage,
    required Map<String, img.Image> pieces,
    required AssetBundle assetBundle,
    required PositionState position,
    required GameNode node,
    required BoardTheme theme,
    required bool flipped,
  }) async {
    final frame = boardImage.clone(noAnimation: true);
    final layout = theme.layout;
    final pieceDiameter = (layout.pieceDiameter * theme.pieceScale).round();

    for (var rank = 0; rank < BoardSquare.rankCount; rank += 1) {
      for (var file = 0; file < BoardSquare.fileCount; file += 1) {
        final piece = position.pieceAt(file, rank);
        if (piece == null) {
          continue;
        }
        final pieceImage = await _pieceImage(
          pieces,
          assetBundle,
          theme.id,
          piece,
          pieceDiameter,
        );
        final center = _centerForSquare(
          BoardSquare(file, rank),
          layout,
          flipped: flipped,
        );
        img.compositeImage(
          frame,
          pieceImage,
          dstX: (center.x - pieceDiameter / 2).round(),
          dstY: (center.y - pieceDiameter / 2).round(),
        );
      }
    }

    final move = node.parsedMove;
    if (move != null) {
      final markerDiameter = (pieceDiameter * 1.12).round();
      final marker = img.copyResize(
        markerImage,
        width: markerDiameter,
        height: markerDiameter,
        interpolation: img.Interpolation.average,
      );
      for (final square in [move.from, move.to]) {
        final center = _centerForSquare(square, layout, flipped: flipped);
        img.compositeImage(
          frame,
          marker,
          dstX: (center.x - markerDiameter / 2).round(),
          dstY: (center.y - markerDiameter / 2).round(),
        );
      }
    }

    return frame;
  }

  Future<img.Image> _pieceImage(
    Map<String, img.Image> pieces,
    AssetBundle assetBundle,
    String boardThemeId,
    Piece piece,
    int pieceDiameter,
  ) async {
    final key = '${piece.fenSymbol}:$pieceDiameter';
    final cached = pieces[key];
    if (cached != null) {
      return cached;
    }
    final decoded = await _loadImage(
      assetBundle,
      pieceAssetPath(boardThemeId, piece),
    );
    final resized = img.copyResize(
      decoded,
      width: pieceDiameter,
      height: pieceDiameter,
      interpolation: img.Interpolation.average,
    );
    pieces[key] = resized;
    return resized;
  }

  _ImagePoint _centerForSquare(
    BoardSquare square,
    BoardThemeLayout layout, {
    required bool flipped,
  }) {
    final displaySquare = flipped
        ? BoardSquare(
            BoardSquare.fileCount - 1 - square.file,
            BoardSquare.rankCount - 1 - square.rank,
          )
        : square;
    return _ImagePoint(
      layout.originX + displaySquare.file * layout.cellWidth,
      layout.originY + displaySquare.rank * layout.cellHeight,
    );
  }

  Future<img.Image> _loadImage(AssetBundle assetBundle, String path) async {
    final data = await assetBundle.load(path);
    final decoded = img.decodeImage(data.buffer.asUint8List());
    if (decoded == null) {
      throw GameAnimationExportException('无法读取动图素材：$path');
    }
    return decoded;
  }

  List<GameNode> _currentPath({
    required GameRecord record,
    required String currentNodeId,
  }) {
    final nodes = <GameNode>[];
    var node =
        record.nodes[currentNodeId] ?? record.nodes[record.currentNodeId];
    while (node != null) {
      nodes.add(node);
      final parentId = node.parentId;
      if (parentId == null) {
        break;
      }
      node = record.nodes[parentId];
    }
    return nodes.reversed.toList(growable: false);
  }
}

abstract class GameAnimationGallerySaver {
  Future<String?> saveGif({
    required String filePath,
    required String displayName,
  });
}

class MethodChannelGameAnimationGallerySaver
    implements GameAnimationGallerySaver {
  const MethodChannelGameAnimationGallerySaver();

  static const _channel = MethodChannel('pikafish/media_store');

  @override
  Future<String?> saveGif({
    required String filePath,
    required String displayName,
  }) async {
    if (!Platform.isAndroid) {
      return filePath;
    }
    return _channel.invokeMethod<String>('saveGifToGallery', {
      'path': filePath,
      'displayName': displayName,
    });
  }
}

class _ImagePoint {
  const _ImagePoint(this.x, this.y);

  final double x;
  final double y;
}
