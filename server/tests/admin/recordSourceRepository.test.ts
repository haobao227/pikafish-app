import { mkdir, readFile, stat } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import {
  RecordSourceRepository,
  createCategoryId
} from '../../src/admin/records/recordSourceRepository.js';

describe('RecordSourceRepository', () => {
  test('creates a category and source directory', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);

    const category = await repo.createCategory({
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false
    });

    expect(category).toMatchObject({
      id: createCategoryId('中局-顺炮专题'),
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题'
    });
    await expect(stat(join(root, 'sources', '中局-顺炮专题'))).resolves.toBeTruthy();
    const config = JSON.parse(await readFile(join(root, 'categories.json'), 'utf8'));
    expect(config.categories).toHaveLength(1);
  });

  test('rejects source directory escaping sources root', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);

    await expect(
      repo.createCategory({
        title: '非法分类',
        sourceDir: '../escape',
        sortOrder: 10,
        accessTier: 'free',
        entitlementKey: null,
        locked: false
      })
    ).rejects.toThrow('分类目录必须位于 sources 目录内');
  });

  test('writes uploaded CBF into category source directory', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    const category = await repo.createCategory({
      title: '中局-顺炮专题',
      sourceDir: '中局-顺炮专题',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false
    });

    const uploaded = await repo.writeCbfSource(category.id, '测试棋谱.cbf', '<xml />');

    expect(uploaded.fileName).toBe('测试棋谱.cbf');
    expect(uploaded.sizeBytes).toBe(Buffer.byteLength('<xml />', 'utf8'));
    await expect(readFile(join(root, 'sources', '中局-顺炮专题', '测试棋谱.cbf'), 'utf8'))
      .resolves.toBe('<xml />');
  });
});

async function makeImportRoot(): Promise<string> {
  const root = join(tmpdir(), `admin-record-source-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  return root;
}
