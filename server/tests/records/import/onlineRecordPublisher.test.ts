import { mkdir, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { loadOnlineRecordImportConfig } from '../../../src/records/import/onlineRecordImportConfig.js';

describe('online record import config', () => {
  test('loads and sorts category import config', async () => {
    const root = await writeImportConfig({
      version: 1,
      categories: [
        {
          id: 'cat-late',
          title: '后排分类',
          sourceDir: '后排分类',
          sortOrder: 20,
          accessTier: 'free',
          entitlementKey: null,
          locked: false
        },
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
    });

    const config = await loadOnlineRecordImportConfig(root);

    expect(config.categories.map((category) => category.id)).toEqual([
      'cat-midgame-wuliupao',
      'cat-late'
    ]);
    expect(config.categories[0]).toMatchObject({
      id: 'cat-midgame-wuliupao',
      sourceDir: '中局-五六炮攻杀技巧'
    });
  });

  test('rejects duplicate category ids', async () => {
    const root = await writeImportConfig({
      version: 1,
      categories: [
        baseCategory('cat-duplicate', '分类一'),
        baseCategory('cat-duplicate', '分类二')
      ]
    });

    await expect(loadOnlineRecordImportConfig(root)).rejects.toThrow(
      'Duplicate import category id: cat-duplicate'
    );
  });

  test('rejects source directories that escape the import source root', async () => {
    const root = await writeImportConfig({
      version: 1,
      categories: [
        {
          ...baseCategory('cat-escape', '越界分类'),
          sourceDir: '../escape'
        }
      ]
    });

    await expect(loadOnlineRecordImportConfig(root)).rejects.toThrow(
      'Import category sourceDir must stay inside sources root'
    );
  });
});

async function writeImportConfig(content: unknown): Promise<string> {
  const root = join(tmpdir(), `record-import-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  await writeFile(join(root, 'categories.json'), JSON.stringify(content));
  return root;
}

function baseCategory(id: string, title: string) {
  return {
    id,
    title,
    sourceDir: title,
    sortOrder: 10,
    accessTier: 'free',
    entitlementKey: null,
    locked: false
  };
}
