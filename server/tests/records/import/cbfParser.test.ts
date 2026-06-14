import { readFile } from 'node:fs/promises';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { parseCbf } from '../../../src/records/import/cbfParser.js';

describe('parseCbf', () => {
  test('parses CBF head, moves, branch flags, and comments', async () => {
    const raw = await readFile(
      join('data', 'online-record-import', 'sources', '中局-五六炮攻杀技巧', '五六炮8进4变.cbf'),
      'utf8'
    );

    const record = parseCbf(raw, '五六炮8进4变.cbf');

    expect(record.name).toBe('五六炮8进4变');
    expect(record.initialFen).toContain('RNBAKABNR w');
    expect(record.dateCreated).toBe('2026-06-13 12:00:00');
    expect(record.dateModified).toBe('2026-06-13 12:00:00');
    expect(record.ecco).toBe('A51');
    expect(record.moves).toHaveLength(3);
    expect(record.moves[0]).toMatchObject({ value: '00-00' });
    expect(record.moves[1]).toMatchObject({
      value: '77-47',
      comment: '红方架中炮。',
      branch: false,
      end: false
    });
  });

  test('parses single move and branch flags', () => {
    const record = parseCbf(
      `<?xml version="1.0" encoding="UTF-8"?>
      <ChineseChessRecord Version="1.0">
        <Head>
          <FEN>9/9/9/9/9/9/9/9/9/9 w - - 0 1</FEN>
        </Head>
        <MoveList>
          <Move value="77-57" branch="1" end="1"><![CDATA[单招分支]]></Move>
        </MoveList>
      </ChineseChessRecord>`,
      'single.cbf'
    );

    expect(record.moves).toEqual([
      {
        value: '77-57',
        branch: true,
        end: true,
        comment: '单招分支'
      }
    ]);
  });

  test('reports missing FEN with file context', () => {
    const raw = '<ChineseChessRecord><Head></Head><MoveList /></ChineseChessRecord>';

    expect(() => parseCbf(raw, 'bad.cbf')).toThrow('bad.cbf: CBF missing Head/FEN');
  });
});
