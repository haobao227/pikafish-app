export type SideToMove = 'w' | 'b';
export type PieceSymbol = string;

export interface FenPosition {
  board: Array<Array<PieceSymbol | null>>;
  sideToMove: SideToMove;
}

export interface Square {
  file: number;
  rank: number;
}

export interface UciMove {
  from: Square;
  to: Square;
}

const rankCount = 10;
const fileCount = 9;
const validPieceSymbols = new Set(['k', 'a', 'b', 'n', 'r', 'c', 'p', 'K', 'A', 'B', 'N', 'R', 'C', 'P']);

export function parseFenPosition(fen: string): FenPosition {
  const fields = fen.trim().split(/\s+/);
  if (fields.length !== 2 && fields.length !== 6) {
    throw new FormatError('FEN must contain 2 or 6 fields');
  }

  return {
    board: parseFenBoard(requiredField(fields, 0)),
    sideToMove: parseSideToMove(requiredField(fields, 1))
  };
}

export function parseFenBoard(boardText: string): Array<Array<PieceSymbol | null>> {
  const ranks = boardText.split('/');
  if (ranks.length !== rankCount) {
    throw new FormatError('FEN board must contain 10 ranks');
  }

  return ranks.map(parseFenRank);
}

export function writeFenPosition(position: FenPosition): string {
  return `${writeFenBoard(position.board)} ${position.sideToMove}`;
}

export function writeFenBoard(board: Array<Array<PieceSymbol | null>>): string {
  if (board.length !== rankCount) {
    throw new FormatError('FEN board must contain 10 ranks');
  }

  return board.map(writeFenRank).join('/');
}

export function applyUciMoveToFen(fen: string, moveText: string): string {
  return writeFenPosition(applyUciMove(parseFenPosition(fen), moveText));
}

export function applyUciMove(position: FenPosition, moveText: string): FenPosition {
  const move = parseUciMove(moveText);
  const piece = pieceAt(position, move.from);
  if (piece === null) {
    throw new Error(`source square is empty: ${moveText}`);
  }

  const board = cloneBoard(position.board);
  board[move.from.rank]![move.from.file] = null;
  board[move.to.rank]![move.to.file] = piece;

  return {
    board,
    sideToMove: position.sideToMove === 'w' ? 'b' : 'w'
  };
}

export function pieceAt(position: FenPosition, square: Square): PieceSymbol | null {
  return position.board[square.rank]?.[square.file] ?? null;
}

export function parseUciMove(move: string): UciMove {
  if (!/^[a-i][0-9][a-i][0-9]$/.test(move)) {
    throw new FormatError(`Invalid UCI move: ${move}`);
  }

  return {
    from: parseUciSquare(move.slice(0, 2)),
    to: parseUciSquare(move.slice(2, 4))
  };
}

function parseFenRank(rankText: string): Array<PieceSymbol | null> {
  const rank: Array<PieceSymbol | null> = [];
  let previousWasDigit = false;

  for (const char of rankText) {
    const emptyCount = Number.parseInt(char, 10);
    if (Number.isInteger(emptyCount) && emptyCount >= 1 && emptyCount <= fileCount) {
      if (previousWasDigit) {
        throw new FormatError('FEN rank cannot contain consecutive digits');
      }
      rank.push(...Array<PieceSymbol | null>(emptyCount).fill(null));
      previousWasDigit = true;
      continue;
    }

    if (!validPieceSymbols.has(char)) {
      throw new FormatError(`Invalid FEN piece: ${char}`);
    }

    rank.push(char);
    previousWasDigit = false;
  }

  if (rank.length !== fileCount) {
    throw new FormatError('FEN rank must be exactly 9 files');
  }

  return rank;
}

function writeFenRank(rank: Array<PieceSymbol | null>): string {
  if (rank.length !== fileCount) {
    throw new FormatError('FEN rank must be exactly 9 files');
  }

  const buffer: string[] = [];
  let emptyCount = 0;
  for (const piece of rank) {
    if (piece === null) {
      emptyCount += 1;
      continue;
    }

    if (emptyCount > 0) {
      buffer.push(String(emptyCount));
      emptyCount = 0;
    }
    buffer.push(piece);
  }

  if (emptyCount > 0) {
    buffer.push(String(emptyCount));
  }

  return buffer.join('');
}

function parseSideToMove(value: string): SideToMove {
  if (value === 'w' || value === 'b') {
    return value;
  }
  throw new FormatError(`Invalid side-to-move: ${value}`);
}

function parseUciSquare(square: string): Square {
  return {
    file: square.charCodeAt(0) - 97,
    rank: rankCount - 1 - Number.parseInt(square[1]!, 10)
  };
}

function cloneBoard(board: Array<Array<PieceSymbol | null>>): Array<Array<PieceSymbol | null>> {
  return board.map((rank) => [...rank]);
}

function requiredField(fields: string[], index: number): string {
  const value = fields[index];
  if (value === undefined) {
    throw new FormatError(`Missing FEN field at index ${index}`);
  }
  return value;
}

export class FormatError extends Error {}
