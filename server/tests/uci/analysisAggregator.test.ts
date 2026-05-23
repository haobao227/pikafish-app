import { describe, expect, test, vi } from 'vitest';

import { AnalysisAggregator } from '../../src/uci/analysisAggregator.js';
import { parseUciInfoLine } from '../../src/uci/uciParser.js';

describe('AnalysisAggregator', () => {
  test('keeps the latest line per multipv', () => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date('2026-05-23T00:00:00.000Z'));

    try {
      const aggregator = new AnalysisAggregator('startpos');
      aggregator.accept(mustParse('info depth 8 multipv 1 score cp 12 nodes 100 nps 200 pv h2e2'));
      aggregator.accept(mustParse('info depth 9 multipv 2 score cp -20 pv h9g7'));
      aggregator.accept(
        mustParse('info depth 10 multipv 1 score cp 30 nodes 300 nps 400 pv b0c2 h9g7')
      );

      vi.setSystemTime(new Date('2026-05-23T00:00:01.250Z'));

      expect(aggregator.snapshot()).toMatchObject({
        type: 'analysis_update',
        fen: 'startpos',
        maxDepth: 10,
        elapsedMs: 1250,
        nodes: 300,
        nps: 400,
        debug: {
          lineCount: 2
        },
        lines: [
          {
            multipv: 1,
            depth: 10,
            scoreCp: 30,
            pv: ['b0c2', 'h9g7'],
            pvCn: ['b0c2', 'h9g7'],
            raw: 'info depth 10 multipv 1 score cp 30 nodes 300 nps 400 pv b0c2 h9g7'
          },
          {
            multipv: 2,
            depth: 9,
            scoreCp: -20,
            pv: ['h9g7'],
            pvCn: ['h9g7'],
            raw: 'info depth 9 multipv 2 score cp -20 pv h9g7'
          }
        ]
      });
    } finally {
      vi.useRealTimers();
    }
  });

  test('keeps displayed pv lines when later stats-only info arrives', () => {
    const aggregator = new AnalysisAggregator('startpos');
    aggregator.accept(mustParse('info depth 8 multipv 1 score cp 12 nodes 100 nps 200 pv h2e2'));
    aggregator.accept(mustParse('info depth 12 multipv 1 nodes 500 nps 900'));

    expect(aggregator.snapshot()).toMatchObject({
      maxDepth: 12,
      nodes: 500,
      nps: 900,
      lines: [
        {
          multipv: 1,
          depth: 8,
          scoreCp: 12,
          pv: ['h2e2'],
          raw: 'info depth 8 multipv 1 score cp 12 nodes 100 nps 200 pv h2e2'
        }
      ],
      debug: {
        lineCount: 1
      }
    });
  });

  test('sorts lines by multipv rank and emits arrows', () => {
    const aggregator = new AnalysisAggregator('startpos');
    aggregator.accept(mustParse('info depth 7 multipv 3 score mate 2 pv a0a1 b0b1'));
    aggregator.accept(mustParse('info depth 8 multipv 1 score cp 50 pv h2e2 h9g7'));
    aggregator.accept(mustParse('info depth 6 multipv 2 score cp 10 pv b0c2'));

    const snapshot = aggregator.snapshot();

    expect(snapshot.lines.map((line) => line.multipv)).toEqual([1, 2, 3]);
    expect(snapshot.lines.map((line) => line.arrows)).toEqual([
      [{ from: 'h2', to: 'e2', rank: 1 }],
      [{ from: 'b0', to: 'c2', rank: 2 }],
      [{ from: 'a0', to: 'a1', rank: 3 }]
    ]);
    expect(snapshot.lines[2]).toMatchObject({
      mate: 2,
      scoreCp: undefined
    });
  });

  test('does not emit arrows for malformed first moves', () => {
    for (const firstMove of ['zzzz', 'hxe2', 'h2e2junk']) {
      const aggregator = new AnalysisAggregator('startpos');
      aggregator.accept(mustParse(`info depth 8 multipv 1 score cp 50 pv ${firstMove}`));

      expect(aggregator.snapshot().lines[0]?.arrows).toEqual([]);
    }
  });

  test('reset clears lines and starts elapsed time over for the new fen', () => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date('2026-05-23T00:00:00.000Z'));

    try {
      const aggregator = new AnalysisAggregator('old-fen');
      aggregator.accept(mustParse('info depth 4 multipv 1 score cp 8 pv h2e2'));

      vi.setSystemTime(new Date('2026-05-23T00:00:02.000Z'));
      aggregator.reset('new-fen');
      vi.setSystemTime(new Date('2026-05-23T00:00:02.300Z'));

      expect(aggregator.snapshot()).toEqual({
        type: 'analysis_update',
        fen: 'new-fen',
        maxDepth: 0,
        elapsedMs: 300,
        lines: [],
        debug: {
          lineCount: 0
        }
      });
    } finally {
      vi.useRealTimers();
    }
  });
});

function mustParse(raw: string) {
  const parsed = parseUciInfoLine(raw);

  if (parsed === null) {
    throw new Error(`Expected valid UCI info line: ${raw}`);
  }

  return parsed;
}
