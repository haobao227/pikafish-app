import 'piece.dart';

const defaultBoardThemeId = 'wood2';

const defaultBoardThemeLayout = BoardThemeLayout(
  sourceWidth: 432,
  sourceHeight: 472,
  originX: 56,
  originY: 56,
  cellWidth: 40,
  cellHeight: 40,
  pieceDiameter: 42,
);

const coordinateCroppedBoardThemeLayout = BoardThemeLayout(
  sourceWidth: 432,
  sourceHeight: 416,
  originX: 56,
  originY: 28,
  cellWidth: 40,
  cellHeight: 40,
  pieceDiameter: 42,
);

const wood2BoardThemeLayout = BoardThemeLayout(
  sourceWidth: 572,
  sourceHeight: 626,
  originX: 66,
  originY: 66,
  cellWidth: 54.875,
  cellHeight: 54.7777777778,
  pieceDiameter: 52,
);

const chessBoardThemeLayout = BoardThemeLayout(
  sourceWidth: 484,
  sourceHeight: 558,
  originX: 31,
  originY: 43,
  cellWidth: 52.625,
  cellHeight: 52.3333333333,
  pieceDiameter: 50,
);

const coordinateCroppedBackgroundCrop = BoardThemeBackgroundCrop(
  top: 28,
  bottom: 28,
);

const availableBoardThemes = [
  BoardTheme(id: 'wood2', menuLabel: '01_wood2', layout: wood2BoardThemeLayout),
  BoardTheme(id: 'default', menuLabel: '02_default'),
  BoardTheme(id: 'chess', menuLabel: '03_chess', layout: chessBoardThemeLayout),
];

class BoardThemeLayout {
  const BoardThemeLayout({
    required this.sourceWidth,
    required this.sourceHeight,
    required this.originX,
    required this.originY,
    required this.cellWidth,
    required this.cellHeight,
    required this.pieceDiameter,
  });

  final double sourceWidth;
  final double sourceHeight;
  final double originX;
  final double originY;
  final double cellWidth;
  final double cellHeight;
  final double pieceDiameter;

  double get aspectRatio => sourceWidth / sourceHeight;
}

class BoardThemeBackgroundCrop {
  const BoardThemeBackgroundCrop({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  bool get isEmpty => left == 0 && top == 0 && right == 0 && bottom == 0;
}

class BoardTheme {
  const BoardTheme({
    required this.id,
    required this.menuLabel,
    this.pieceScale = 1.0,
    this.layout = defaultBoardThemeLayout,
    this.backgroundSourceWidth,
    this.backgroundSourceHeight,
    this.backgroundCrop = const BoardThemeBackgroundCrop(),
  });

  final String id;
  final String menuLabel;
  final double pieceScale;
  final BoardThemeLayout layout;
  final double? backgroundSourceWidth;
  final double? backgroundSourceHeight;
  final BoardThemeBackgroundCrop backgroundCrop;

  double get assetSourceWidth => backgroundSourceWidth ?? layout.sourceWidth;

  double get assetSourceHeight => backgroundSourceHeight ?? layout.sourceHeight;
}

BoardTheme boardThemeById(String id) {
  for (final theme in availableBoardThemes) {
    if (theme.id == id) {
      return theme;
    }
  }
  return availableBoardThemes.first;
}

String boardAssetPath(String themeId) {
  return 'assets/themes/${_safeThemeId(themeId)}/board/board.png';
}

String pieceAssetPath(String themeId, Piece piece) {
  final colorPrefix = piece.color == PieceColor.red ? 'r' : 'b';
  final roleSuffix = switch (piece.role) {
    PieceRole.king => 'k',
    PieceRole.advisor => 'a',
    PieceRole.bishop => 'b',
    PieceRole.knight => 'n',
    PieceRole.rook => 'r',
    PieceRole.cannon => 'c',
    PieceRole.pawn => 'p',
  };
  return 'assets/themes/${_safeThemeId(themeId)}/pieces/$colorPrefix$roleSuffix.png';
}

String selectionMaskAssetPath(String themeId) {
  return 'assets/themes/${_safeThemeId(themeId)}/pieces/mask.png';
}

String lastMoveMaskAssetPath(String themeId) {
  return 'assets/themes/${_safeThemeId(themeId)}/pieces/mask2.png';
}

String normalizeBoardThemeId(String? themeId) {
  if (themeId == null || themeId.trim().isEmpty) {
    return defaultBoardThemeId;
  }
  return _safeThemeId(themeId.trim());
}

String _safeThemeId(String themeId) {
  final normalized = themeId.trim();
  final valid = RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(normalized);
  if (!valid) {
    return defaultBoardThemeId;
  }
  for (final theme in availableBoardThemes) {
    if (theme.id == normalized) {
      return normalized;
    }
  }
  return defaultBoardThemeId;
}
