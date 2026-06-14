import { describe, expect, test } from 'vitest';

import { parseCbf } from '../../../src/records/import/cbfParser.js';
import { convertCbfToPfc } from '../../../src/records/import/cbfToPfcConverter.js';

describe('convertCbfToPfc', () => {
  test('converts a short CBF file into App PFC JSON', () => {
    const cbf = parseCbf(shortCbfFixture, '五六炮8进4变.cbf');

    const pfc = convertCbfToPfc(cbf, {
      recordId: 'rec-midgame-wuliupao-test',
      categoryId: 'cat-midgame-wuliupao',
      title: '五六炮8进4变',
      version: 1,
      checksum: 'sha256:test',
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    expect(pfc.format).toBe('pikafish.pfc');
    expect(pfc.pfcVersion).toBe(1);
    expect(pfc.source).toBe('subscription');
    expect(pfc.remoteRecordId).toBe('rec-midgame-wuliupao-test');
    expect(pfc.remoteVersion).toBe(1);
    expect(pfc.nodes).toHaveLength(3);
    expect(pfc.nodes[1]).toMatchObject({
      parentId: 'root',
      moveUci: 'h2e2',
      moveText: '炮二平五',
      comment: '红方架中炮。'
    });
  });

  test('preserves CBF branches as PFC children', () => {
    const cbf = parseCbf(
      `<?xml version="1.0" encoding="UTF-8"?>
      <ChineseChessRecord Version="1.0">
        <Head>
          <Name>分支测试</Name>
          <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
        </Head>
        <MoveList>
          <Move value="00-00" />
          <Move value="77-47" branch="1" />
          <Move value="19-27" end="1" />
          <Move value="17-27" />
        </MoveList>
      </ChineseChessRecord>`,
      'branch.cbf'
    );

    const pfc = convertCbfToPfc(cbf, {
      recordId: 'rec-branch',
      categoryId: 'cat-midgame-wuliupao',
      title: '分支测试',
      version: 1,
      checksum: 'sha256:branch',
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    const root = pfc.nodes.find((node) => node.id === 'root')!;
    expect(root.children).toEqual(['n1', 'n3']);
    expect(root.mainChildId).toBe('n1');
  });

  test('reports move conversion errors with move context', () => {
    const cbf = parseCbf(
      `<?xml version="1.0" encoding="UTF-8"?>
      <ChineseChessRecord Version="1.0">
        <Head>
          <Name>错误测试</Name>
          <FEN>9/9/9/9/9/9/9/9/9/9 w - - 0 1</FEN>
        </Head>
        <MoveList>
          <Move value="00-00" />
          <Move value="77-47" />
        </MoveList>
      </ChineseChessRecord>`,
      'bad.cbf'
    );

    expect(() =>
      convertCbfToPfc(cbf, {
        recordId: 'rec-bad',
        categoryId: 'cat-midgame-wuliupao',
        title: '错误测试',
        version: 1,
        checksum: 'sha256:bad',
        now: new Date('2026-06-13T12:00:00.000+08:00')
      })
    ).toThrow('moveIndex=1 value=77-47');
  });
});

const shortCbfFixture = `<?xml version="1.0" encoding="UTF-8"?>
<ChineseChessRecord Version="1.0">
  <Head>
    <Name>五六炮8进4变</Name>
    <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
  </Head>
  <MoveList>
    <Move value="00-00" />
    <Move value="77-47"><![CDATA[红方架中炮。]]></Move>
    <Move value="19-27" />
  </MoveList>
</ChineseChessRecord>`;
