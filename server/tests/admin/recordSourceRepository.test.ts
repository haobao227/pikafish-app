import { mkdir, readFile, readdir, stat, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import {
  RecordSourceRepository,
  createCategoryId
} from '../../src/admin/records/recordSourceRepository.js';

describe('RecordSourceRepository', () => {
  test('creates a published category and source directory', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);

    const category = await repo.createCategory({
      title: 'middle-game',
      sourceDir: 'middle-game',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      published: true
    });

    expect(category).toMatchObject({
      id: createCategoryId('middle-game'),
      title: 'middle-game',
      sourceDir: 'middle-game',
      published: true
    });
    await expect(repo.listCategories()).resolves.toMatchObject([{ published: true }]);
    await expect(stat(join(root, 'sources', 'middle-game'))).resolves.toBeTruthy();
    const config = JSON.parse(await readFile(join(root, 'categories.json'), 'utf8'));
    expect(config.categories).toHaveLength(1);
  });

  test('rejects source directory escaping sources root', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);

    await expect(
      repo.createCategory({
        title: 'illegal-category',
        sourceDir: '../escape',
        sortOrder: 10,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        published: true
      })
    ).rejects.toThrow();
  });

  test('rejects non-canonical source directories', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);

    await expect(
      repo.createCategory({
        title: 'tail-slash',
        sourceDir: 'middle-game/',
        sortOrder: 10,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        published: true
      })
    ).rejects.toThrow();
    await expect(
      repo.createCategory({
        title: 'double-slash',
        sourceDir: 'middle-game//copy',
        sortOrder: 20,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        published: true
      })
    ).rejects.toThrow();
  });

  test('rejects persisted source directory escaping sources root', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    await writeCategories(root, [
      {
        id: 'cat-escape',
        title: 'escape',
        sourceDir: '../escape',
        sortOrder: 10,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        published: true
      }
    ]);

    await expect(repo.listCategories()).rejects.toThrow('sources');
  });

  test('rejects persisted non-canonical source directory', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    await writeCategories(root, [
      {
        id: 'cat-tail-slash',
        title: 'tail-slash',
        sourceDir: 'middle-game/',
        sortOrder: 10,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        published: true
      }
    ]);

    await expect(repo.listCategories()).rejects.toThrow();
  });

  test('writes uploaded CBF into category source directory with default metadata', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    const category = await repo.createCategory({
      title: 'middle-game',
      sourceDir: 'middle-game',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      published: true
    });

    const uploaded = await repo.writeCbfSource(category.id, 'demo.cbf', '<xml />');

    expect(uploaded).toEqual({
      fileName: 'demo.cbf',
      title: 'demo',
      sizeBytes: Buffer.byteLength('<xml />', 'utf8'),
      sortOrder: 10,
      published: true
    });
    await expect(readFile(join(root, 'sources', 'middle-game', 'demo.cbf'), 'utf8')).resolves.toBe(
      '<xml />'
    );
    await expect(repo.listSourceFiles(category.id)).resolves.toEqual([uploaded]);
  });

  test('rejects uploaded CBF file names with path separators', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    const category = await repo.createCategory({
      title: 'middle-game',
      sourceDir: 'middle-game',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      published: true
    });

    for (const fileName of ['../evil.cbf', 'folder/demo.cbf', 'folder\\demo.cbf']) {
      await expect(repo.writeCbfSource(category.id, fileName, 'evil')).rejects.toThrow();
    }

    await expect(stat(join(root, 'sources', 'evil.cbf'))).rejects.toThrow();
    await expect(stat(join(root, 'sources', 'middle-game', 'folder'))).rejects.toThrow();
    await expect(stat(join(root, 'sources', 'middle-game', 'folder\\demo.cbf'))).rejects.toThrow();
    await expect(readdir(join(root, 'sources', 'middle-game'))).resolves.toEqual([]);
  });

  test('lists source files with existing metadata and indexed fallback sort order', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    const category = await repo.createCategory({
      title: 'middle-game',
      sourceDir: 'middle-game',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      published: true
    });
    const dir = join(root, 'sources', 'middle-game');
    await writeFile(join(dir, 'alpha.cbf'), 'alpha', 'utf8');
    await writeFile(join(dir, 'bravo.cbf'), 'bravo', 'utf8');
    await writeFile(join(dir, 'charlie.cbf'), 'charlie', 'utf8');
    await writeFile(
      join(root, 'source-records.json'),
      `${JSON.stringify(
        {
          version: 1,
          records: {
            'middle-game/bravo.cbf': {
              title: 'Bravo title',
              sortOrder: 70,
              published: false
            }
          }
        },
        null,
        2
      )}\n`,
      'utf8'
    );

    await expect(repo.listSourceFiles(category.id)).resolves.toEqual([
      {
        fileName: 'alpha.cbf',
        title: 'alpha',
        sizeBytes: Buffer.byteLength('alpha', 'utf8'),
        sortOrder: 10,
        published: true
      },
      {
        fileName: 'bravo.cbf',
        title: 'Bravo title',
        sizeBytes: Buffer.byteLength('bravo', 'utf8'),
        sortOrder: 70,
        published: false
      },
      {
        fileName: 'charlie.cbf',
        title: 'charlie',
        sizeBytes: Buffer.byteLength('charlie', 'utf8'),
        sortOrder: 30,
        published: true
      }
    ]);
  });

  test('keeps existing metadata when uploading the same file name', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    const category = await repo.createCategory({
      title: 'middle-game',
      sourceDir: 'middle-game',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      published: true
    });
    await writeFile(
      join(root, 'source-records.json'),
      `${JSON.stringify(
        {
          version: 1,
          records: {
            'middle-game/demo.cbf': {
              title: 'Existing title',
              sortOrder: 40,
              published: false
            }
          }
        },
        null,
        2
      )}\n`,
      'utf8'
    );

    const uploaded = await repo.writeCbfSource(category.id, 'demo.cbf', 'new content');

    expect(uploaded).toEqual({
      fileName: 'demo.cbf',
      title: 'Existing title',
      sizeBytes: Buffer.byteLength('new content', 'utf8'),
      sortOrder: 40,
      published: false
    });
    await expect(repo.listSourceFiles(category.id)).resolves.toEqual([uploaded]);
  });

  test('returns default title when metadata title is null', async () => {
    const root = await makeImportRoot();
    const repo = new RecordSourceRepository(root);
    const category = await repo.createCategory({
      title: 'middle-game',
      sourceDir: 'middle-game',
      sortOrder: 20,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      published: true
    });
    const dir = join(root, 'sources', 'middle-game');
    await writeFile(join(dir, 'demo.cbf'), 'demo', 'utf8');
    await writeFile(
      join(root, 'source-records.json'),
      `${JSON.stringify(
        {
          version: 1,
          records: {
            'middle-game/demo.cbf': {
              title: null,
              sortOrder: 40,
              published: false
            }
          }
        },
        null,
        2
      )}\n`,
      'utf8'
    );

    const sources = await repo.listSourceFiles(category.id);

    expect(sources[0]).toEqual({
      fileName: 'demo.cbf',
      title: 'demo',
      sizeBytes: Buffer.byteLength('demo', 'utf8'),
      sortOrder: 40,
      published: false
    });
    expect(typeof sources[0]?.title).toBe('string');
  });
});

async function makeImportRoot(): Promise<string> {
  const root = join(tmpdir(), `admin-record-source-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  return root;
}

async function writeCategories(root: string, categories: unknown[]): Promise<void> {
  await writeFile(
    join(root, 'categories.json'),
    `${JSON.stringify({ version: 1, categories }, null, 2)}\n`,
    'utf8'
  );
}
