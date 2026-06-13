import { mkdir, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { OnlineRecordCatalog } from '../../src/records/onlineRecordCatalog.js';

describe('OnlineRecordCatalog', () => {
  test('loads categories and records from a static catalog', async () => {
    const root = await makeCatalogRoot();
    const catalog = new OnlineRecordCatalog(root);

    const categories = await catalog.listCategories();
    const records = await catalog.listRecords('cat-midgame-wuliupao');

    expect(categories).toHaveLength(1);
    expect(categories[0]).toMatchObject({
      id: 'cat-midgame-wuliupao',
      title: '中局-五六炮攻杀技巧',
      recordCount: 1,
      locked: false
    });
    expect(records).toHaveLength(1);
    expect(records[0]).toMatchObject({
      id: 'rec-wuliupao-001',
      categoryId: 'cat-midgame-wuliupao',
      title: '五六炮炮8进4变',
      fileName: '五六炮炮8进4变.pfc'
    });
  });

  test('rejects record files outside the catalog root', async () => {
    const root = await makeCatalogRoot({ pfcPath: '../escape.pfc' });
    const catalog = new OnlineRecordCatalog(root);

    await expect(catalog.readPfc('rec-wuliupao-001')).rejects.toThrow(
      'Record file must stay inside online record root'
    );
  });
});

async function makeCatalogRoot(options: { pfcPath?: string } = {}) {
  const root = join(tmpdir(), `online-records-${Date.now()}-${Math.random()}`);
  await mkdir(join(root, 'pfc'), { recursive: true });
  await writeFile(
    join(root, 'catalog.json'),
    JSON.stringify({
      version: 1,
      updatedAt: '2026-06-13T12:00:00.000+08:00',
      categories: [
        {
          id: 'cat-midgame-wuliupao',
          title: '中局-五六炮攻杀技巧',
          sortOrder: 10,
          accessTier: 'free',
          entitlementKey: null,
          locked: false,
          updatedAt: '2026-06-13T12:00:00.000+08:00'
        }
      ],
      records: [
        {
          id: 'rec-wuliupao-001',
          categoryId: 'cat-midgame-wuliupao',
          title: '五六炮炮8进4变',
          fileName: '五六炮炮8进4变.pfc',
          pfcPath: options.pfcPath ?? 'pfc/rec-wuliupao-001.pfc',
          version: 1,
          checksum: 'sha256:rec-wuliupao-001-v1',
          sizeBytes: 58320,
          accessTier: 'free',
          entitlementKey: null,
          locked: false,
          sortOrder: 10,
          updatedAt: '2026-06-13T12:00:00.000+08:00'
        }
      ]
    })
  );
  await writeFile(join(root, 'pfc', 'rec-wuliupao-001.pfc'), '{"format":"pikafish.pfc"}');
  return root;
}
