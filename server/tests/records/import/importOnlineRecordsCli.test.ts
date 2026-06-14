import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { runImportOnlineRecordsCli } from '../../../src/records/import/importOnlineRecordsCli.js';

describe('runImportOnlineRecordsCli', () => {
  test('publishes online records and prints a Chinese summary', async () => {
    const fixtureRoot = join(tmpdir(), `record-cli-${Date.now()}-${Math.random()}`);
    const importRoot = join(fixtureRoot, 'import');
    const outputRoot = join(fixtureRoot, 'online-records');
    const sourceDir = join(importRoot, 'sources', '中局-五六炮攻杀技巧');
    await mkdir(sourceDir, { recursive: true });
    await writeFile(
      join(importRoot, 'categories.json'),
      JSON.stringify({
        version: 1,
        categories: [
          {
            id: 'cat-midgame-wuliupao',
            title: '中局-五六炮攻杀技巧',
            sourceDir: '中局-五六炮攻杀技巧',
            sortOrder: 10,
            accessTier: 'free',
            entitlementKey: null,
            locked: false
          }
        ]
      })
    );
    await writeFile(
      join(sourceDir, '五六炮8进4变.cbf'),
      `<?xml version="1.0" encoding="UTF-8"?>
      <ChineseChessRecord Version="1.0">
        <Head>
          <Name>五六炮8进4变</Name>
          <FEN>${startingFen}</FEN>
        </Head>
        <MoveList>
          <Move value="00-00" />
          <Move value="77-47" />
        </MoveList>
      </ChineseChessRecord>`
    );

    const lines: string[] = [];
    const errors: string[] = [];
    const code = await runImportOnlineRecordsCli({
      env: {
        NODE_ENV: 'test',
        ONLINE_RECORD_IMPORT_ROOT: importRoot,
        ONLINE_RECORD_ROOT: outputRoot
      },
      now: new Date('2026-06-13T12:00:00.000+08:00'),
      writeLine: (message) => lines.push(message),
      writeError: (message) => errors.push(message)
    });

    expect(code).toBe(0);
    expect(errors).toEqual([]);
    expect(lines).toEqual([
      '线上棋谱导入完成',
      '分类: 1',
      '成功: 1',
      '失败: 0'
    ]);

    const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(catalog.records[0]).toMatchObject({
      title: '五六炮8进4变',
      version: 1
    });
  });
});

const startingFen =
  'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1';
