import {
  applyUciMove,
  parseFenPosition,
  parseUciMove,
  pieceAt,
  type FenPosition,
  type PieceSymbol,
  type Square
} from '../xiangqi/xiangqiPosition.js';

type PieceColor = 'red' | 'black';
type PieceRole = 'king' | 'advisor' | 'bishop' | 'knight' | 'rook' | 'cannon' | 'pawn';

interface Piece {
  color: PieceColor;
  role: PieceRole;
}

const rankCount = 10;
const fileCount = 9;
const chineseDigits = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九'] as const;

const redPieceNames: Record<PieceRole, string> = {
  king: '帅',
  advisor: '仕',
  bishop: '相',
  knight: '马',
  rook: '车',
  cannon: '炮',
  pawn: '兵'
};

const blackPieceNames: Record<PieceRole, string> = {
  king: '将',
  advisor: '士',
  bishop: '象',
  knight: '马',
  rook: '车',
  cannon: '炮',
  pawn: '卒'
};

const fenRoles: Record<string, PieceRole> = {
  k: 'king',
  a: 'advisor',
  b: 'bishop',
  n: 'knight',
  r: 'rook',
  c: 'cannon',
  p: 'pawn'
};

export function uciToChineseMove(fen: string, move: string): string {
  try {
    const position = parseFenPosition(fen);
    return moveToChinese(position, move) ?? move;
  } catch {
    return move;
  }
}

export function pvToChineseMoves(fen: string, pv: string[]): string[] {
  let position: FenPosition;
  try {
    position = parseFenPosition(fen);
  } catch {
    return [...pv];
  }

  return pv.map((move) => {
    const notation = moveToChinese(position, move) ?? move;
    try {
      position = applyUciMove(position, move);
    } catch {
      // Keep converting later PV moves from the last valid position.
    }
    return notation;
  });
}

export function uciToChineseFallback(move: string): string {
  return move;
}

export function pvToChineseFallback(pv: string[]): string[] {
  return pv.map(uciToChineseFallback);
}

function moveToChinese(position: FenPosition, moveText: string): string | null {
  let move;
  try {
    move = parseUciMove(moveText);
  } catch {
    return null;
  }

  const piece = pieceFromSymbol(pieceAt(position, move.from));
  if (piece === null) {
    return null;
  }

  const prefix = movePrefix(position, piece, move.from);
  const action = moveAction(piece, move.from, move.to);
  const suffix = moveSuffix(piece, move.from, move.to);

  return `${prefix}${action}${suffix}`;
}

function movePrefix(position: FenPosition, piece: Piece, from: Square): string {
  const sameFilePieces = sameRolePiecesOnFile(position, piece, from.file);
  if (sameFilePieces.length >= 2) {
    const ordered = sameFilePieces.sort((left, right) =>
      piece.color === 'red' ? left.rank - right.rank : right.rank - left.rank
    );
    const index = ordered.findIndex((square) => square.file === from.file && square.rank === from.rank);
    const prefix = disambiguationPrefix(index, ordered.length);
    if (prefix !== null) {
      return `${prefix}${pieceName(piece)}`;
    }
  }

  return `${pieceName(piece)}${sideNumber(piece.color, fileNumber(piece.color, from.file))}`;
}

function moveAction(piece: Piece, from: Square, to: Square): string {
  if (to.file === from.file) {
    return isAdvance(piece.color, from, to) ? '进' : '退';
  }
  if (usesDestinationFileForVerticalMove(piece.role)) {
    return isAdvance(piece.color, from, to) ? '进' : '退';
  }
  return '平';
}

function moveSuffix(piece: Piece, from: Square, to: Square): string {
  if (to.file !== from.file || usesDestinationFileForVerticalMove(piece.role)) {
    return sideNumber(piece.color, fileNumber(piece.color, to.file));
  }

  return sideNumber(piece.color, Math.abs(to.rank - from.rank));
}

function usesDestinationFileForVerticalMove(role: PieceRole): boolean {
  return role === 'knight' || role === 'advisor' || role === 'bishop';
}

function isAdvance(color: PieceColor, from: Square, to: Square): boolean {
  return color === 'red' ? to.rank < from.rank : to.rank > from.rank;
}

function pieceName(piece: Piece): string {
  return piece.color === 'red' ? redPieceNames[piece.role] : blackPieceNames[piece.role];
}

function fileNumber(color: PieceColor, file: number): number {
  return color === 'red' ? fileCount - file : file + 1;
}

function sideNumber(color: PieceColor, value: number): string {
  return color === 'red' ? chineseDigits[value] ?? `${value}` : `${value}`;
}

function disambiguationPrefix(index: number, length: number): string | null {
  if (length === 2) {
    return index === 0 ? '前' : index === 1 ? '后' : null;
  }
  if (length === 3) {
    return ['前', '中', '后'][index] ?? null;
  }
  return null;
}

function sameRolePiecesOnFile(position: FenPosition, piece: Piece, file: number): Square[] {
  const squares: Square[] = [];
  for (let rank = 0; rank < rankCount; rank += 1) {
    const candidate = pieceFromSymbol(position.board[rank]?.[file] ?? null);
    if (candidate?.color === piece.color && candidate.role === piece.role) {
      squares.push({ file, rank });
    }
  }
  return squares;
}

function pieceFromSymbol(symbol: PieceSymbol | null): Piece | null {
  if (symbol === null) {
    return null;
  }
  const role = fenRoles[symbol.toLowerCase()];
  if (role === undefined) {
    return null;
  }

  return {
    color: symbol === symbol.toUpperCase() ? 'red' : 'black',
    role
  };
}
