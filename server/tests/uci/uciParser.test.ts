import { describe, expect, test } from 'vitest';

import { parseBestMoveLine, parseUciInfoLine } from '../../src/uci/uciParser.js';

describe('parseUciInfoLine', () => {
  test('parses centipawn info lines with principal variation', () => {
    const raw =
      'info depth 29 seldepth 38 multipv 2 score cp 78 nodes 266112000 nps 49463000 time 5400 pv h2e2 h9g7 b0c2';

    expect(parseUciInfoLine(raw)).toEqual({
      kind: 'info',
      raw,
      depth: 29,
      multipv: 2,
      scoreCp: 78,
      mate: undefined,
      nodes: 266112000,
      nps: 49463000,
      elapsedMs: 5400,
      pv: ['h2e2', 'h9g7', 'b0c2']
    });
  });

  test('parses mate scores', () => {
    const raw = 'info depth 12 multipv 1 score mate 3 pv h2e2';

    expect(parseUciInfoLine(raw)).toMatchObject({
      kind: 'info',
      raw,
      depth: 12,
      multipv: 1,
      scoreCp: undefined,
      mate: 3,
      pv: ['h2e2']
    });
  });

  test('returns null for non-info lines', () => {
    expect(parseUciInfoLine('readyok')).toBeNull();
  });
});

describe('parseBestMoveLine', () => {
  test('parses bestmove lines with ponder moves', () => {
    expect(parseBestMoveLine('bestmove h2e2 ponder h9g7')).toEqual({
      bestmove: 'h2e2',
      ponder: 'h9g7'
    });
  });
});
