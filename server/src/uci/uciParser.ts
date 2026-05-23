export interface ParsedInfoLine {
  kind: 'info';
  raw: string;
  depth?: number;
  multipv: 1 | 2 | 3;
  scoreCp?: number;
  mate?: number;
  nodes?: number;
  nps?: number;
  elapsedMs?: number;
  pv: string[];
}

export interface ParsedBestMoveLine {
  bestmove: string;
  ponder?: string;
}

export function parseUciInfoLine(raw: string): ParsedInfoLine | null {
  const tokens = raw.trim().split(/\s+/);

  if (tokens[0] !== 'info') {
    return null;
  }

  const parsed: ParsedInfoLine = {
    kind: 'info',
    raw,
    multipv: 1,
    pv: []
  };

  for (let index = 1; index < tokens.length; index += 1) {
    const token = tokens[index];

    switch (token) {
      case 'depth':
        parsed.depth = parseInteger(tokens[index + 1]);
        index += 1;
        break;
      case 'multipv': {
        const multipv = parseInteger(tokens[index + 1]);
        if (multipv === 1 || multipv === 2 || multipv === 3) {
          parsed.multipv = multipv;
        }
        index += 1;
        break;
      }
      case 'score': {
        const scoreKind = tokens[index + 1];
        const scoreValue = parseInteger(tokens[index + 2]);

        if (scoreKind === 'cp') {
          parsed.scoreCp = scoreValue;
          parsed.mate = undefined;
        } else if (scoreKind === 'mate') {
          parsed.mate = scoreValue;
          parsed.scoreCp = undefined;
        }

        index += 2;
        break;
      }
      case 'nodes':
        parsed.nodes = parseInteger(tokens[index + 1]);
        index += 1;
        break;
      case 'nps':
        parsed.nps = parseInteger(tokens[index + 1]);
        index += 1;
        break;
      case 'time':
        parsed.elapsedMs = parseInteger(tokens[index + 1]);
        index += 1;
        break;
      case 'pv':
        parsed.pv = tokens.slice(index + 1);
        index = tokens.length;
        break;
      default:
        break;
    }
  }

  return parsed;
}

export function parseBestMoveLine(raw: string): ParsedBestMoveLine | null {
  const tokens = raw.trim().split(/\s+/);

  if (tokens[0] !== 'bestmove' || tokens[1] === undefined) {
    return null;
  }

  const parsed: ParsedBestMoveLine = {
    bestmove: tokens[1]
  };

  const ponderIndex = tokens.indexOf('ponder');
  if (ponderIndex >= 0 && tokens[ponderIndex + 1] !== undefined) {
    parsed.ponder = tokens[ponderIndex + 1];
  }

  return parsed;
}

function parseInteger(value: string | undefined): number | undefined {
  if (value === undefined || !/^-?\d+$/.test(value)) {
    return undefined;
  }

  return Number.parseInt(value, 10);
}
