import { mkdir, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { RecordAdminService } from '../../src/admin/records/recordAdminService.js';

describe('RecordAdminService', () => {
  test('uploads CBF, publishes online records, stores last result, and writes audit log', async () => {
    const root = await makeTempRoot();
    const importRoot = join(root, 'online-record-import');
    const outputRoot = join(root, 'online-records');
    const adminDataRoot = join(root, 'admin');
    const service = new RecordAdminService({
      importRoot,
      outputRoot,
      adminDataRoot,
      now: () => new Date('2026-06-14T12:00:00.000+08:00')
    });

    const category = await service.createCategory({
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题',
      sortOrder: 10,
      accessTier: 'free',
      entitlementKey: null,
      locked: false
    });

    await service.uploadCbf(category.id, {
      fileName: '测试棋谱.cbf',
      contentBase64: Buffer.from(validCbf, 'utf8').toString('base64')
    });

    const result = await service.publish();

    expect(result).toMatchObject({
      categoryCount: 1,
      successCount: 1,
      failureCount: 0,
      failures: []
    });
    expect(await readFile(join(outputRoot, 'catalog.json'), 'utf8')).toContain('测试棋谱');
    expect(await readFile(join(outputRoot, 'pfc', '测试棋谱.pfc'), 'utf8')).toContain(
      '炮二平五'
    );

    const lastImport = JSON.parse(
      await readFile(join(adminDataRoot, 'last-import-result.json'), 'utf8')
    );
    expect(lastImport).toMatchObject({
      time: '2026-06-14T04:00:00.000Z',
      result: {
        categoryCount: 1,
        successCount: 1,
        failureCount: 0,
        failures: []
      }
    });

    const auditLog = await readFile(join(adminDataRoot, 'audit-log.jsonl'), 'utf8');
    expect(auditLog).toContain('record.publish');
    expect(auditLog).toContain('success=1, failure=0');
  });
});

async function makeTempRoot(): Promise<string> {
  const root = join(tmpdir(), `record-admin-service-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  return root;
}

const validCbf = `<?xml version="1.0" encoding="UTF-8"?>
<ChineseChessRecord Version="1.0">
  <Head>
    <Name>测试棋谱</Name>
    <FEN>rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1</FEN>
  </Head>
  <MoveList>
    <Move value="00-00" />
    <Move value="77-47"><![CDATA[第一步注释]]></Move>
  </MoveList>
</ChineseChessRecord>`;
