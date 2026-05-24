type PieceColor = 'red' | 'black';
type PieceRole = 'king' | 'advisor' | 'bishop' | 'knight' | 'rook' | 'cannon' | 'pawn';

interface Piece {
  color: PieceColor;
  role: PieceRole;
}

interface Square {
  file: number;
  rank: number;
}

interface UciMove {
  from: Square;
  to: Square;
}

interface Position {
  board: Array<Array<Piece | null>>;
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
  const position = parseFen(fen);
  if (position === null) {
    return move;
  }

  return moveToChinese(position, move) ?? move;
}

export function pvToChineseMoves(fen: string, pv: string[]): string[] {
  const position = parseFen(fen);
  if (position === null) {
    return [...pv];
  }

  return pv.map((move) => {
    const notation = moveToChinese(position, move) ?? move;
    applyUciMove(position, move);
    return notation;
  });
}

export function uciToChineseFallback(move: string): string {
  return move;
}

export function pvToChineseFallback(pv: string[]): string[] {
  return pv.map(uciToChineseFallback);
}

function moveToChinese(position: Position, moveText: string): string | null {
  const move = parseUciMove(moveText);
  if (move === null) {
    return null;
  }

  const piece = pieceAt(position, move.from);
  if (piece === null) {
    return null;
  }

  const prefix = movePrefix(position, piece, move.from);
  const action = moveAction(piece, move.from, move.to);
  const suffix = moveSuffix(piece, move.from, move.to);

  return `${prefix}${action}${suffix}`;
}

function movePrefix(position: Position, piece: Piece, from: Square): string {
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

function sameRolePiecesOnFile(position: Position, piece: Piece, file: number): Square[] {
  const squares: Square[] = [];
  for (let rank = 0; rank < rankCount; rank += 1) {
    const candidate = position.board[rank]?.[file];
    if (candidate?.color === piece.color && candidate.role === piece.role) {
      squares.push({ file, rank });
    }
  }
  return squares;
}

function applyUciMove(position: Position, moveText: string): void {
  const move = parseUciMove(moveText);
  if (move === null) {
    return;
  }

  const piece = pieceAt(position, move.from);
  if (piece === null) {
    return;
  }

  position.board[move.from.rank]![move.from.file] = null;
  position.board[move.to.rank]![move.to.file] = piece;
}

function pieceAt(position: Position, square: Square): Piece | null {
  return position.board[square.rank]?.[square.file] ?? null;
}

function parseFen(fen: string): Position | null {
  const boardField = fen.trim().split(/\s+/)[0];
  if (boardField === undefined) {
    return null;
  }

  const ranks = boardField.split('/');
  if (ranks.length !== rankCount) {
    return null;
  }

  const board: Array<Array<Piece | null>> = [];
  for (const rankText of ranks) {
    const rank = parseFenRank(rankText);
    if (rank === null) {
      return null;
    }
    board.push(rank);
  }

  return { board };
}

function parseFenRank(rankText: string): Array<Piece | null> | null {
  const rank: Array<Piece | null> = [];
  for (const char of rankText) {
    const emptyCount = Number.parseInt(char, 10);
    if (Number.isInteger(emptyCount) && emptyCount >= 1 && emptyCount <= fileCount) {
      rank.push(...Array<Piece | null>(emptyCount).fill(null));
      continue;
    }

    const piece = pieceFromFenSymbol(char);
    if (piece === null) {
      return null;
    }
    rank.push(piece);
  }

  return rank.length === fileCount ? rank : null;
}

function pieceFromFenSymbol(symbol: string): Piece | null {
  const role = fenRoles[symbol.toLowerCase()];
  if (role === undefined) {
    return null;
  }

  return {
    color: symbol === symbol.toUpperCase() ? 'red' : 'black',
    role
  };
}

function parseUciMove(move: string): UciMove | null {
  if (!/^[a-i][0-9][a-i][0-9]$/.test(move)) {
    return null;
  }

  return {
    from: parseUciSquare(move.slice(0, 2)),
    to: parseUciSquare(move.slice(2, 4))
  };
}

function parseUciSquare(square: string): Square {
  return {
    file: square.charCodeAt(0) - 97,
    rank: rankCount - 1 - Number.parseInt(square[1]!, 10)
  };
}
