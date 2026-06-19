import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { loadOnlineRecordImportConfig } from '../../../src/records/import/onlineRecordImportConfig.js';
import { publishOnlineRecords } from '../../../src/records/import/onlineRecordPublisher.js';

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

  test('filters unpublished categories from import config', async () => {
    const root = await writeImportConfig({
      version: 1,
      categories: [
        {
          ...baseCategory('cat-hidden', 'hidden-category'),
          sortOrder: 5,
          published: false
        },
        {
          ...baseCategory('cat-visible', 'visible-category'),
          sortOrder: 20,
          published: true
        }
      ]
    });

    const config = await loadOnlineRecordImportConfig(root);

    expect(config.categories.map((category) => category.id)).toEqual(['cat-visible']);
  });

  test('defaults legacy categories without published to visible', async () => {
    const root = await writeImportConfig({
      version: 1,
      categories: [baseCategory('cat-legacy', 'legacy-category')]
    });

    const config = await loadOnlineRecordImportConfig(root);

    expect(config.categories).toHaveLength(1);
    expect(config.categories[0]).toMatchObject({
      id: 'cat-legacy',
      published: true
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

async function writeImportConfig(
  content: unknown,
  root = join(tmpdir(), `record-import-${Date.now()}-${Math.random()}`)
): Promise<string> {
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

describe('publishOnlineRecords', () => {
  test('publishes CBF files into catalog, PFC files, originals, and import state', async () => {
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixture();
    await writeCbf(sourceDir, '五六炮8进4变.cbf', {
      name: '五六炮8进4变',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });

    const result = await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    expect(result).toMatchObject({
      categoryCount: 1,
      successCount: 1,
      failureCount: 0,
      failures: []
    });

    const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(catalog.categories).toHaveLength(1);
    expect(catalog.categories[0]).toMatchObject({
      id: 'cat-midgame-wuliupao',
      title: '中局-五六炮攻杀技巧',
      updatedAt: '2026-06-13T04:00:00.000Z'
    });
    expect(catalog.records).toHaveLength(1);
    expect(catalog.records[0]).toMatchObject({
      categoryId: 'cat-midgame-wuliupao',
      title: '五六炮8进4变',
      fileName: '五六炮8进4变.pfc',
      pfcPath: 'pfc/五六炮8进4变.pfc',
      version: 1,
      accessTier: 'free',
      locked: false
    });

    const pfc = JSON.parse(await readFile(join(outputRoot, catalog.records[0].pfcPath), 'utf8'));
    expect(pfc).toMatchObject({
      format: 'pikafish.pfc',
      remoteRecordId: catalog.records[0].id,
      remoteCategoryId: 'cat-midgame-wuliupao',
      remoteVersion: 1
    });
    expect(await readFile(join(outputRoot, 'original', '五六炮8进4变.cbf'), 'utf8'))
      .toContain('<Name>五六炮8进4变</Name>');

    const state = JSON.parse(await readFile(join(outputRoot, 'import-state.json'), 'utf8'));
    expect(state.records[catalog.records[0].id]).toMatchObject({
      publishedVersion: 1,
      sourceRelativePath: '中局-五六炮攻杀技巧/五六炮8进4变.cbf'
    });
  });

  test('falls back to readable source file title and keeps CBF comments', async () => {
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixture();
    await writeCbf(sourceDir, '五六炮之车八进五车一进二(1).cbf', {
      name: '无标题',
      moves:
        '<Move value="00-00" /><Move value="77-47"><![CDATA[这个是个思路 但是不太好]]></Move>'
    });

    const result = await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    expect(result.failureCount).toBe(0);

    const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(catalog.records[0]).toMatchObject({
      title: '五六炮之车八进五车一进二(1)',
      fileName: '五六炮之车八进五车一进二(1).pfc',
      pfcPath: 'pfc/五六炮之车八进五车一进二(1).pfc'
    });

    const pfc = JSON.parse(await readFile(join(outputRoot, catalog.records[0].pfcPath), 'utf8'));
    expect(pfc.title).toBe('五六炮之车八进五车一进二(1)');
    expect(pfc.nodes).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          moveText: '炮二平五',
          comment: '这个是个思路 但是不太好'
        })
      ])
    );
    expect(
      await readFile(join(outputRoot, 'original', '五六炮之车八进五车一进二(1).cbf'), 'utf8')
    ).toContain('<Name>无标题</Name>');
  });

  test('keeps version for unchanged source and increments for changed source', async () => {
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixture();
    const sourceFile = '五六炮8进4变.cbf';
    const writeSource = async (comment: string) => {
      await writeCbf(sourceDir, sourceFile, {
        name: '五六炮8进4变',
        moves: `<Move value="00-00" /><Move value="77-47"><![CDATA[${comment}]]></Move>`
      });
    };

    const publish = async (isoDate: string) =>
      publishOnlineRecords({ importRoot, outputRoot, now: new Date(isoDate) });
    const readVersion = async () => {
      const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
      return catalog.records[0].version;
    };

    await writeSource('第一次发布');
    await publish('2026-06-13T12:00:00.000+08:00');
    expect(await readVersion()).toBe(1);
    const firstCatalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));

    await publish('2026-06-13T12:10:00.000+08:00');
    expect(await readVersion()).toBe(1);
    const secondCatalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(secondCatalog.updatedAt).toBe(firstCatalog.updatedAt);
    expect(secondCatalog.categories[0].updatedAt).toBe(firstCatalog.categories[0].updatedAt);

    await writeSource('内容已修改');
    await publish('2026-06-13T12:20:00.000+08:00');
    expect(await readVersion()).toBe(2);
  });

  test('does not replace previous output when one CBF file fails', async () => {
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixture();
    await writeCbf(sourceDir, '合法棋谱.cbf', {
      name: '合法棋谱',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });

    const firstResult = await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });
    expect(firstResult.failureCount).toBe(0);
    const previousCatalog = await readFile(join(outputRoot, 'catalog.json'), 'utf8');

    await writeCbf(sourceDir, '非法棋谱.cbf', {
      name: '非法棋谱',
      fen: '9/9/9/9/9/9/9/9/9/9 w - - 0 1',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });

    const secondResult = await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:20:00.000+08:00')
    });
    expect(secondResult.failureCount).toBe(1);
    expect(secondResult.failures[0]?.sourcePath).toContain('非法棋谱.cbf');
    expect(await readFile(join(outputRoot, 'catalog.json'), 'utf8')).toBe(previousCatalog);
  });

  test('omits unpublished categories from catalog', async () => {
    const category = {
      ...baseCategory('cat-hidden', 'hidden-category'),
      published: false
    };
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixtureForCategory(category);
    await writeCbf(sourceDir, 'hidden.cbf', {
      name: 'Hidden CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });

    const result = await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    expect(result).toMatchObject({
      categoryCount: 0,
      successCount: 0,
      failureCount: 0
    });

    const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(catalog.categories).toEqual([]);
    expect(catalog.records).toEqual([]);
  });

  test('omits unpublished source records from catalog', async () => {
    const category = baseCategory('cat-meta', 'meta-category');
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixtureForCategory(category);
    await writeCbf(sourceDir, 'visible.cbf', {
      name: 'Visible CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });
    await writeCbf(sourceDir, 'hidden.cbf', {
      name: 'Hidden CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });
    await writeSourceRecordMetadata(importRoot, {
      'meta-category/hidden.cbf': {
        title: 'Hidden metadata title',
        sortOrder: 20,
        published: false
      }
    });

    const result = await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    expect(result.failureCount).toBe(0);
    const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(catalog.records.map((record: { fileName: string }) => record.fileName)).toEqual([
      'visible.pfc'
    ]);
  });

  test('uses source record metadata title and sort order', async () => {
    const category = baseCategory('cat-meta', 'meta-category');
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixtureForCategory(category);
    await writeCbf(sourceDir, 'alpha.cbf', {
      name: 'Alpha CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });
    await writeCbf(sourceDir, 'beta.cbf', {
      name: 'Beta CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });
    await writeSourceRecordMetadata(importRoot, {
      'meta-category/alpha.cbf': {
        title: 'Alpha Metadata Title',
        sortOrder: 90,
        published: true
      },
      'meta-category/beta.cbf': {
        title: null,
        sortOrder: 30,
        published: true
      }
    });

    const result = await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });

    expect(result.failureCount).toBe(0);
    const catalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(catalog.records).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          title: 'Alpha Metadata Title',
          fileName: 'Alpha Metadata Title.pfc',
          sortOrder: 90
        }),
        expect.objectContaining({
          title: 'Beta CBF Title',
          sortOrder: 30
        })
      ])
    );

    const metadataRecord = catalog.records.find(
      (record: { title: string }) => record.title === 'Alpha Metadata Title'
    );
    const pfc = JSON.parse(await readFile(join(outputRoot, metadataRecord.pfcPath), 'utf8'));
    expect(pfc.title).toBe('Alpha Metadata Title');
  });

  test('keeps catalog timestamp stable for unchanged duplicate metadata titles', async () => {
    const category = baseCategory('cat-meta', 'meta-category');
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixtureForCategory(category);
    await writeCbf(sourceDir, 'alpha.cbf', {
      name: 'Alpha CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });
    await writeCbf(sourceDir, 'beta.cbf', {
      name: 'Beta CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });
    await writeSourceRecordMetadata(importRoot, {
      'meta-category/alpha.cbf': {
        title: 'Shared Metadata Title',
        sortOrder: 10,
        published: true
      },
      'meta-category/beta.cbf': {
        title: 'Shared Metadata Title',
        sortOrder: 20,
        published: true
      }
    });

    await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });
    const firstCatalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));
    expect(firstCatalog.records.map((record: { fileName: string }) => record.fileName)).toEqual([
      'Shared Metadata Title.pfc',
      expect.stringMatching(/^Shared Metadata Title-[a-f0-9]{8}\.pfc$/)
    ]);

    await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:20:00.000+08:00')
    });
    const secondCatalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));

    expect(secondCatalog.updatedAt).toBe(firstCatalog.updatedAt);
    expect(secondCatalog.records.map((record: { fileName: string }) => record.fileName)).toEqual(
      firstCatalog.records.map((record: { fileName: string }) => record.fileName)
    );
  });

  test('updates catalog timestamp when source record metadata changes', async () => {
    const category = baseCategory('cat-meta', 'meta-category');
    const { importRoot, outputRoot, sourceDir } = await writePublisherFixtureForCategory(category);
    await writeCbf(sourceDir, 'alpha.cbf', {
      name: 'Alpha CBF Title',
      moves: '<Move value="00-00" /><Move value="77-47" />'
    });

    await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:00:00.000+08:00')
    });
    const firstCatalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));

    await writeSourceRecordMetadata(importRoot, {
      'meta-category/alpha.cbf': {
        title: 'Alpha Metadata Title',
        sortOrder: 40,
        published: true
      }
    });
    await publishOnlineRecords({
      importRoot,
      outputRoot,
      now: new Date('2026-06-13T12:20:00.000+08:00')
    });
    const secondCatalog = JSON.parse(await readFile(join(outputRoot, 'catalog.json'), 'utf8'));

    expect(secondCatalog.updatedAt).not.toBe(firstCatalog.updatedAt);
    expect(secondCatalog.records[0]).toMatchObject({
      title: 'Alpha Metadata Title',
      version: 2,
      sortOrder: 40
    });
  });
});

async function writePublisherFixture(options: { category?: ReturnType<typeof baseCategory> } = {}) {
  const fixtureRoot = join(tmpdir(), `record-publish-${Date.now()}-${Math.random()}`);
  const importRoot = join(fixtureRoot, 'import');
  const outputRoot = join(fixtureRoot, 'online-records');
  const sourceDir = join(importRoot, 'sources', '中局-五六炮攻杀技巧');
  await mkdir(sourceDir, { recursive: true });
  await writeImportConfig(
    {
      version: 1,
      categories: [baseCategory('cat-midgame-wuliupao', '中局-五六炮攻杀技巧')]
    },
    importRoot
  );

  return { importRoot, outputRoot, sourceDir };
}

async function writePublisherFixtureForCategory(category: ReturnType<typeof baseCategory>) {
  const fixtureRoot = join(tmpdir(), `record-publish-${Date.now()}-${Math.random()}`);
  const importRoot = join(fixtureRoot, 'import');
  const outputRoot = join(fixtureRoot, 'online-records');
  const sourceDir = join(importRoot, 'sources', category.sourceDir);
  await mkdir(sourceDir, { recursive: true });
  await writeImportConfig(
    {
      version: 1,
      categories: [category]
    },
    importRoot
  );

  return { importRoot, outputRoot, sourceDir };
}

async function writeSourceRecordMetadata(
  importRoot: string,
  records: Record<string, { title: string | null; sortOrder: number; published: boolean }>
): Promise<void> {
  await writeFile(
    join(importRoot, 'source-records.json'),
    JSON.stringify({
      version: 1,
      records
    })
  );
}

async function writeCbf(
  sourceDir: string,
  fileName: string,
  options: { name: string; moves: string; fen?: string }
): Promise<void> {
  await writeFile(
    join(sourceDir, fileName),
    `<?xml version="1.0" encoding="UTF-8"?>
    <ChineseChessRecord Version="1.0">
      <Head>
        <Name>${options.name}</Name>
        <FEN>${options.fen ?? startingFen}</FEN>
      </Head>
      <MoveList>${options.moves}</MoveList>
    </ChineseChessRecord>`
  );
}

const startingFen =
  'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w - - 0 1';
