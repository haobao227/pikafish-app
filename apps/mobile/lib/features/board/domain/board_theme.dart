import 'piece.dart';

const defaultBoardThemeId = 'default';

const availableBoardThemes = [
  BoardTheme(id: defaultBoardThemeId, menuLabel: '01_default'),
  BoardTheme(id: 'trial', menuLabel: '02_trial', pieceScale: 0.90),
  BoardTheme(id: 'wood', menuLabel: '03_wood', pieceScale: 0.90),
  BoardTheme(id: 'wood2', menuLabel: '04_wood2', pieceScale: 0.90),
];

class BoardTheme {
  const BoardTheme({
    required this.id,
    required this.menuLabel,
    this.pieceScale = 1.0,
  });

  final String id;
  final String menuLabel;
  final double pieceScale;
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
  return valid ? normalized : defaultBoardThemeId;
}
