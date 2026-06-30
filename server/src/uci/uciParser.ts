export interface ParsedInfoLine {
  kind: 'info';
  raw: string;
  depth?: number;
  multipv: 1 | 2 | 3 | 4 | 5 | 6;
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
      case 'depth': {
        const depth = parseInteger(tokens[index + 1]);
        if (depth !== undefined) {
          parsed.depth = depth;
          index += 1;
        }
        break;
      }
      case 'multipv': {
        const multipv = parseInteger(tokens[index + 1]);
        if (multipv === undefined || multipv < 1 || multipv > 6) {
          return null;
        }

        parsed.multipv = multipv as ParsedInfoLine['multipv'];
        index += 1;
        break;
      }
      case 'score': {
        const scoreKind = tokens[index + 1];
        const scoreValue = parseInteger(tokens[index + 2]);

        if (scoreKind === 'cp' && scoreValue !== undefined) {
          parsed.scoreCp = scoreValue;
          parsed.mate = undefined;
          index += 2;
        } else if (scoreKind === 'mate' && scoreValue !== undefined) {
          parsed.mate = scoreValue;
          parsed.scoreCp = undefined;
          index += 2;
        } else if (scoreKind === 'cp' || scoreKind === 'mate') {
          index += 1;
        }

        break;
      }
      case 'nodes': {
        const nodes = parseInteger(tokens[index + 1]);
        if (nodes !== undefined) {
          parsed.nodes = nodes;
          index += 1;
        }
        break;
      }
      case 'nps': {
        const nps = parseInteger(tokens[index + 1]);
        if (nps !== undefined) {
          parsed.nps = nps;
          index += 1;
        }
        break;
      }
      case 'time': {
        const elapsedMs = parseInteger(tokens[index + 1]);
        if (elapsedMs !== undefined) {
          parsed.elapsedMs = elapsedMs;
          index += 1;
        }
        break;
      }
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
