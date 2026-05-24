import { describe, expect, test } from 'vitest';

import { pvToChineseMoves } from '../../src/uci/chineseMoves.js';

const startFen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

describe('Chinese move conversion', () => {
  test('converts common red opening moves from UCI coordinates', () => {
    expect(pvToChineseMoves(startFen, ['h2e2'])).toEqual(['炮二平五']);
    expect(pvToChineseMoves(startFen, ['b0c2'])).toEqual(['马八进七']);
    expect(pvToChineseMoves(startFen, ['c3c4'])).toEqual(['兵七进一']);
  });

  test('converts black moves with black-side file numbers', () => {
    expect(pvToChineseMoves(startFen, ['h9g7'])).toEqual(['马8进7']);
    expect(pvToChineseMoves(startFen, ['h7e7'])).toEqual(['炮8平5']);
  });

  test('updates the board while converting a principal variation', () => {
    expect(pvToChineseMoves(startFen, ['h2e2', 'h9g7', 'b0c2'])).toEqual([
      '炮二平五',
      '马8进7',
      '马八进七'
    ]);
  });

  test('uses front and back prefixes for same-file pieces', () => {
    const stackedRooksFen = '9/9/9/9/9/9/9/R8/9/R8 w';

    expect(pvToChineseMoves(stackedRooksFen, ['a2a3'])).toEqual(['前车进一']);
    expect(pvToChineseMoves(stackedRooksFen, ['a0a1'])).toEqual(['后车进一']);
  });

  test('falls back to UCI text for malformed or unplayable moves', () => {
    expect(pvToChineseMoves(startFen, ['zzzz', 'a4a5'])).toEqual(['zzzz', 'a4a5']);
  });
});
