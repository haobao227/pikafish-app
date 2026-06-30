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

  test('returns null for invalid explicit multipv values', () => {
    expect(parseUciInfoLine('info multipv 0 score cp 78 pv h2e2')).toBeNull();
    expect(parseUciInfoLine('info multipv 6 score cp 78 pv h2e2')).toMatchObject({
      multipv: 6
    });
    expect(parseUciInfoLine('info multipv 7 score cp 78 pv h2e2')).toBeNull();
    expect(parseUciInfoLine('info multipv nope score cp 78 pv h2e2')).toBeNull();
  });

  test('defaults missing multipv to one', () => {
    expect(parseUciInfoLine('info score cp 78 pv h2e2')).toMatchObject({
      multipv: 1,
      scoreCp: 78,
      pv: ['h2e2']
    });
  });

  test('preserves later fields after missing depth value', () => {
    const parsed = parseUciInfoLine('info depth score cp 78 pv h2e2');

    expect(parsed?.depth).toBeUndefined();
    expect(parsed).toMatchObject({
      multipv: 1,
      scoreCp: 78,
      pv: ['h2e2']
    });
  });

  test('preserves later fields after missing nodes value', () => {
    const parsed = parseUciInfoLine('info nodes pv h2e2');

    expect(parsed?.nodes).toBeUndefined();
    expect(parsed).toMatchObject({
      multipv: 1,
      pv: ['h2e2']
    });
  });

  test('parses score lowerbound annotations', () => {
    expect(parseUciInfoLine('info score cp 12 lowerbound pv h2e2')).toMatchObject({
      scoreCp: 12,
      pv: ['h2e2']
    });
  });

  test('parses empty principal variations', () => {
    expect(parseUciInfoLine('info depth 3 pv')).toMatchObject({
      depth: 3,
      pv: []
    });
  });

  test('ignores unknown tokens before principal variation', () => {
    expect(parseUciInfoLine('info string searching pv h2e2')).toMatchObject({
      multipv: 1,
      pv: ['h2e2']
    });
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
