import { describe, expect, test } from 'vitest';

import { cbfMoveToUci } from '../../../src/records/import/cbfMove.js';
import {
  applyUciMoveToFen,
  parseFenBoard,
  writeFenBoard
} from '../../../src/xiangqi/xiangqiPosition.js';

describe('CBF move and Xiangqi position helpers', () => {
  test('converts CBF coordinates to UCI coordinates', () => {
    expect(cbfMoveToUci('77-57')).toBe('h2f2');
    expect(cbfMoveToUci('19-27')).toBe('b0c2');
  });

  test('applies a UCI move and toggles side to move', () => {
    const fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

    expect(applyUciMoveToFen(fen, 'h2e2')).toBe(
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C2C4/9/RNBAKABNR b'
    );
  });

  test('rejects a move whose source square is empty', () => {
    const fen = '9/9/9/9/9/9/9/9/9/9 w';

    expect(() => applyUciMoveToFen(fen, 'h2e2')).toThrow('source square is empty');
  });

  test('round-trips a FEN board', () => {
    const board = parseFenBoard('9/9/9/9/9/9/9/9/9/9');
    expect(writeFenBoard(board)).toBe('9/9/9/9/9/9/9/9/9/9');
  });
});
