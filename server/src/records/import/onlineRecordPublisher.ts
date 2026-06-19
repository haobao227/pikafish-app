import {
  mkdir,
  readFile,
  readdir,
  rename,
  rm,
  stat,
  writeFile
} from 'node:fs/promises';
import { createHash } from 'node:crypto';
import { basename, extname, join, relative, resolve, sep } from 'node:path';

import { parseCbf } from './cbfParser.js';
import { convertCbfToPfc, type PfcRecordJson } from './cbfToPfcConverter.js';
import {
  loadOnlineRecordImportConfig,
  type OnlineRecordImportCategory
} from './onlineRecordImportConfig.js';
import {
  defaultSourceRecordMetadata,
  loadSourceRecordMetadata,
  sourceRecordKey,
  type SourceRecordMetadata
} from './onlineRecordSourceMetadata.js';

export interface PublishOnlineRecordsOptions {
  importRoot: string;
  outputRoot: string;
  now: Date;
}

export interface PublishOnlineRecordsResult {
  categoryCount: number;
  successCount: number;
  failureCount: number;
  failures: Array<{ sourcePath: string; message: string }>;
}

interface ImportState {
  version: 1;
  records: Record<string, ImportStateRecord>;
}

interface ImportStateRecord {
  sourceChecksum: string;
  publishedChecksum: string;
  publishedVersion: number;
  sourceRelativePath: string;
  updatedAt: string;
}

interface CatalogSnapshot {
  updatedAt?: string;
  categories?: CatalogSnapshotCategory[];
  records?: CatalogSnapshotRecord[];
}

interface CatalogSnapshotCategory {
  id: string;
  title?: string;
  sortOrder?: number;
  accessTier?: string;
  entitlementKey?: string | null;
  locked?: boolean;
  updatedAt?: string;
}

interface CatalogSnapshotRecord {
  id: string;
  categoryId: string;
  title?: string;
  fileName?: string;
  pfcPath?: string;
  sortOrder?: number;
}

interface PublishedRecord {
  category: OnlineRecordImportCategory;
  sourcePath: string;
  sourceRelativePath: string;
  sourceContent: string;
  sourceChecksum: string;
  recordId: string;
  title: string;
  outputBaseName: string;
  version: number;
  updatedAt: string;
  pfc: PfcRecordJson;
  pfcText: string;
  publishedChecksum: string;
  sortOrder: number;
  changed: boolean;
}

export async function publishOnlineRecords(
  options: PublishOnlineRecordsOptions
): Promise<PublishOnlineRecordsResult> {
  const importRoot = resolve(options.importRoot);
  const outputRoot = resolve(options.outputRoot);
  const nowText = options.now.toISOString();
  const config = await loadOnlineRecordImportConfig(importRoot);
  const sourceMetadata = await loadSourceRecordMetadata(importRoot);
  const previousState = await loadImportState(outputRoot);
  const previousCatalog = await loadCatalogSnapshot(outputRoot);

  const records: PublishedRecord[] = [];
  const failures: Array<{ sourcePath: string; message: string }> = [];

  for (const category of config.categories) {
    const sourceRoot = resolve(importRoot, 'sources');
    const categorySourceDir = resolve(sourceRoot, category.sourceDir);
    const sourceFiles = await listCbfFiles(categorySourceDir);

    for (const [index, sourcePath] of sourceFiles.entries()) {
      const fileName = basename(sourcePath);
      const metadata =
        sourceMetadata.records[sourceRecordKey(category.sourceDir, fileName)] ??
        defaultSourceRecordMetadata({
          fileName,
          sortOrder: (index + 1) * 10
        });
      if (!metadata.published) {
        continue;
      }

      try {
        records.push(
          await convertSourceFile({
            category,
            importRoot,
            sourcePath,
            previousState,
            nowText,
            metadata
          })
        );
      } catch (error) {
        failures.push({
          sourcePath: normalizePath(relative(importRoot, sourcePath)),
          message: error instanceof Error ? error.message : String(error)
        });
      }
    }
  }

  if (failures.length > 0) {
    return {
      categoryCount: config.categories.length,
      successCount: records.length,
      failureCount: failures.length,
      failures
    };
  }

  await publishOutputDirectory({
    outputRoot,
    nowText,
    categories: config.categories,
    records,
    previousCatalog
  });

  return {
    categoryCount: config.categories.length,
    successCount: records.length,
    failureCount: 0,
    failures: []
  };
}

async function convertSourceFile(input: {
  category: OnlineRecordImportCategory;
  importRoot: string;
  sourcePath: string;
  previousState: ImportState;
  nowText: string;
  metadata: SourceRecordMetadata;
}): Promise<PublishedRecord> {
  const sourceContent = await readFile(input.sourcePath, 'utf8');
  const sourceRelativePath = normalizePath(
    relative(resolve(input.importRoot, 'sources'), input.sourcePath)
  );
  const sourceChecksum = checksum('sha256', sourceContent);
  const recordId = createRecordId(input.category.id, sourceRelativePath);
  const previousRecord = input.previousState.records[recordId];
  const sourceChanged = previousRecord === undefined || previousRecord.sourceChecksum !== sourceChecksum;
  let version =
    previousRecord === undefined
      ? 1
      : previousRecord.sourceChecksum === sourceChecksum
        ? previousRecord.publishedVersion
        : previousRecord.publishedVersion + 1;
  let updatedAt =
    previousRecord !== undefined && previousRecord.sourceChecksum === sourceChecksum
      ? previousRecord.updatedAt
      : input.nowText;

  const cbf = parseCbf(sourceContent, basename(input.sourcePath));
  const sourceTitle = basename(input.sourcePath, extname(input.sourcePath));
  const metadataTitle = input.metadata.title?.trim() ?? '';
  const title =
    metadataTitle.length > 0 ? metadataTitle : chooseRecordTitle(cbf.name, sourceTitle);
  let pfc = convertCbfToPfc(cbf, {
    recordId,
    categoryId: input.category.id,
    title,
    version,
    checksum: sourceChecksum,
    now: new Date(updatedAt)
  });
  let pfcText = `${JSON.stringify(pfc, null, 2)}\n`;
  let publishedChecksum = checksum('sha256', pfcText);

  if (
    previousRecord !== undefined &&
    !sourceChanged &&
    previousRecord.publishedChecksum !== publishedChecksum
  ) {
    version = previousRecord.publishedVersion + 1;
    updatedAt = input.nowText;
    pfc = convertCbfToPfc(cbf, {
      recordId,
      categoryId: input.category.id,
      title,
      version,
      checksum: sourceChecksum,
      now: new Date(updatedAt)
    });
    pfcText = `${JSON.stringify(pfc, null, 2)}\n`;
    publishedChecksum = checksum('sha256', pfcText);
  }

  return {
    category: input.category,
    sourcePath: input.sourcePath,
    sourceRelativePath,
    sourceContent,
    sourceChecksum,
    recordId,
    title,
    outputBaseName: sanitizeFileBaseName(title),
    version,
    updatedAt,
    pfc,
    pfcText,
    publishedChecksum,
    sortOrder: input.metadata.sortOrder,
    changed:
      previousRecord === undefined ||
      previousRecord.sourceChecksum !== sourceChecksum ||
      previousRecord.publishedChecksum !== publishedChecksum
  };
}

async function publishOutputDirectory(input: {
  outputRoot: string;
  nowText: string;
  categories: OnlineRecordImportCategory[];
  records: PublishedRecord[];
  previousCatalog: CatalogSnapshot | null;
}): Promise<void> {
  const temporaryRoot = `${input.outputRoot}.tmp-${process.pid}-${Date.now()}`;
  const backupRoot = `${input.outputRoot}.bak-${process.pid}-${Date.now()}`;

  await rm(temporaryRoot, { recursive: true, force: true });
  await mkdir(join(temporaryRoot, 'pfc'), { recursive: true });
  await mkdir(join(temporaryRoot, 'original'), { recursive: true });

  const pfcFileNames = assignOutputFileNames(input.records, 'pfc');
  const originalFileNames = assignOutputFileNames(input.records, 'cbf');
  const catalogUpdatedAt = chooseCatalogUpdatedAt(
    input.previousCatalog,
    input.categories,
    input.records,
    pfcFileNames,
    input.nowText
  );
  const catalog = {
    version: 1,
    updatedAt: catalogUpdatedAt,
    categories: input.categories.map((category) => ({
      id: category.id,
      title: category.title,
      sortOrder: category.sortOrder,
      accessTier: category.accessTier,
      entitlementKey: category.entitlementKey,
      locked: category.locked,
      updatedAt: chooseCategoryUpdatedAt(input.previousCatalog, category, input.records, input.nowText)
    })),
    records: input.records.map((record) => ({
      id: record.recordId,
      categoryId: record.category.id,
      title: record.title,
      fileName: pfcFileNames.get(record.recordId),
      pfcPath: `pfc/${pfcFileNames.get(record.recordId)}`,
      version: record.version,
      checksum: record.sourceChecksum,
      sizeBytes: Buffer.byteLength(record.pfcText, 'utf8'),
      accessTier: record.category.accessTier,
      entitlementKey: record.category.entitlementKey,
      locked: record.category.locked,
      sortOrder: record.sortOrder,
      updatedAt: record.updatedAt
    }))
  };

  const nextState: ImportState = {
    version: 1,
    records: Object.fromEntries(
      input.records.map((record) => [
        record.recordId,
        {
          sourceChecksum: record.sourceChecksum,
          publishedChecksum: record.publishedChecksum,
          publishedVersion: record.version,
          sourceRelativePath: record.sourceRelativePath,
          updatedAt: record.updatedAt
        }
      ])
    )
  };

  await writeFile(join(temporaryRoot, 'catalog.json'), `${JSON.stringify(catalog, null, 2)}\n`);
  await writeFile(join(temporaryRoot, 'import-state.json'), `${JSON.stringify(nextState, null, 2)}\n`);

  for (const record of input.records) {
    await writeFile(join(temporaryRoot, 'pfc', pfcFileNames.get(record.recordId)!), record.pfcText);
    await writeFile(
      join(temporaryRoot, 'original', originalFileNames.get(record.recordId)!),
      record.sourceContent
    );
  }

  const outputExists = await pathExists(input.outputRoot);
  try {
    if (outputExists) {
      await rm(backupRoot, { recursive: true, force: true });
      await rename(input.outputRoot, backupRoot);
    }
    await rename(temporaryRoot, input.outputRoot);
    await rm(backupRoot, { recursive: true, force: true });
  } catch (error) {
    await rm(input.outputRoot, { recursive: true, force: true });
    if (await pathExists(backupRoot)) {
      await rename(backupRoot, input.outputRoot);
    }
    throw error;
  } finally {
    await rm(temporaryRoot, { recursive: true, force: true });
  }
}

async function listCbfFiles(sourceDir: string): Promise<string[]> {
  const entries = await readdir(sourceDir, { withFileTypes: true });
  return entries
    .filter((entry) => entry.isFile() && entry.name.toLowerCase().endsWith('.cbf'))
    .map((entry) => join(sourceDir, entry.name))
    .sort((left, right) => basename(left).localeCompare(basename(right), 'zh-Hans-CN'));
}

async function loadImportState(outputRoot: string): Promise<ImportState> {
  const statePath = resolve(outputRoot, 'import-state.json');
  if (!(await pathExists(statePath))) {
    return { version: 1, records: {} };
  }

  const raw = await readFile(statePath, 'utf8');
  const parsed = JSON.parse(raw) as Partial<ImportState>;
  return {
    version: 1,
    records: parsed.records ?? {}
  };
}

async function loadCatalogSnapshot(outputRoot: string): Promise<CatalogSnapshot | null> {
  const catalogPath = resolve(outputRoot, 'catalog.json');
  if (!(await pathExists(catalogPath))) {
    return null;
  }

  const raw = await readFile(catalogPath, 'utf8');
  return JSON.parse(raw) as CatalogSnapshot;
}

async function pathExists(path: string): Promise<boolean> {
  try {
    await stat(path);
    return true;
  } catch {
    return false;
  }
}

function chooseCatalogUpdatedAt(
  previousCatalog: CatalogSnapshot | null,
  categories: OnlineRecordImportCategory[],
  records: PublishedRecord[],
  pfcFileNames: Map<string, string>,
  nowText: string
): string {
  if (
    previousCatalog === null ||
    records.some((record) => record.changed) ||
    records.some((record) => hasRecordMetadataChanged(previousCatalog, record, pfcFileNames)) ||
    hasRecordSetChanged(previousCatalog, records) ||
    hasCategorySetChanged(previousCatalog, categories) ||
    categories.some((category) => {
      const previousCategory = previousCatalog.categories?.find((item) => item.id === category.id);
      return previousCategory === undefined || hasCategoryMetadataChanged(previousCategory, category);
    })
  ) {
    return nowText;
  }

  return previousCatalog.updatedAt ?? nowText;
}

function hasRecordMetadataChanged(
  previousCatalog: CatalogSnapshot,
  record: PublishedRecord,
  pfcFileNames: Map<string, string>
): boolean {
  const previousRecord = previousCatalog.records?.find((item) => item.id === record.recordId);
  if (previousRecord === undefined) {
    return true;
  }

  const expectedFileName = pfcFileNames.get(record.recordId);
  return (
    previousRecord.title !== record.title ||
    previousRecord.fileName !== expectedFileName ||
    previousRecord.pfcPath !== `pfc/${expectedFileName}` ||
    previousRecord.sortOrder !== record.sortOrder
  );
}

function chooseCategoryUpdatedAt(
  previousCatalog: CatalogSnapshot | null,
  category: OnlineRecordImportCategory,
  records: PublishedRecord[],
  nowText: string
): string {
  const previousCategory = previousCatalog?.categories?.find((item) => item.id === category.id);
  if (
    previousCatalog === null ||
    previousCategory === undefined ||
    hasCategoryMetadataChanged(previousCategory, category) ||
    hasCategoryRecordSetChanged(previousCatalog, category.id, records) ||
    records.some((record) => record.category.id === category.id && record.changed)
  ) {
    return nowText;
  }

  return previousCategory.updatedAt ?? nowText;
}

function hasCategoryMetadataChanged(
  previousCategory: CatalogSnapshotCategory,
  category: OnlineRecordImportCategory
): boolean {
  return (
    previousCategory.title !== category.title ||
    previousCategory.sortOrder !== category.sortOrder ||
    previousCategory.accessTier !== category.accessTier ||
    previousCategory.entitlementKey !== category.entitlementKey ||
    previousCategory.locked !== category.locked
  );
}

function hasCategorySetChanged(
  previousCatalog: CatalogSnapshot,
  categories: OnlineRecordImportCategory[]
): boolean {
  return !sameSet(
    new Set(previousCatalog.categories?.map((category) => category.id) ?? []),
    new Set(categories.map((category) => category.id))
  );
}

function hasRecordSetChanged(
  previousCatalog: CatalogSnapshot,
  records: PublishedRecord[]
): boolean {
  return !sameSet(
    new Set(previousCatalog.records?.map((record) => record.id) ?? []),
    new Set(records.map((record) => record.recordId))
  );
}

function hasCategoryRecordSetChanged(
  previousCatalog: CatalogSnapshot,
  categoryId: string,
  records: PublishedRecord[]
): boolean {
  return !sameSet(
    new Set(
      previousCatalog.records
        ?.filter((record) => record.categoryId === categoryId)
        .map((record) => record.id) ?? []
    ),
    new Set(records.filter((record) => record.category.id === categoryId).map((record) => record.recordId))
  );
}

function sameSet(left: Set<string>, right: Set<string>): boolean {
  if (left.size !== right.size) {
    return false;
  }

  for (const item of left) {
    if (!right.has(item)) {
      return false;
    }
  }
  return true;
}

function createRecordId(categoryId: string, sourceRelativePath: string): string {
  const categorySlug = categoryId.startsWith('cat-') ? categoryId.slice(4) : categoryId;
  const suffix = createHash('sha1')
    .update(`${categoryId}/${sourceRelativePath}`)
    .digest('hex')
    .slice(0, 8);
  return `rec-${categorySlug}-${suffix}`;
}

function chooseRecordTitle(cbfName: string, sourceTitle: string): string {
  const title = cbfName.trim();
  if (title.length === 0 || title === '无标题' || title === '未命名') {
    return sourceTitle;
  }

  return title;
}

function assignOutputFileNames(records: PublishedRecord[], extension: 'pfc' | 'cbf'): Map<string, string> {
  const used = new Set<string>();
  const fileNames = new Map<string, string>();

  for (const record of records) {
    const baseName = record.outputBaseName.length > 0 ? record.outputBaseName : record.recordId;
    let fileName = `${baseName}.${extension}`;
    if (used.has(fileName)) {
      fileName = `${baseName}-${record.recordId.slice(-8)}.${extension}`;
    }
    used.add(fileName);
    fileNames.set(record.recordId, fileName);
  }

  return fileNames;
}

function sanitizeFileBaseName(fileName: string): string {
  const sanitized = fileName.replace(/[<>:"/\\|?*\u0000-\u001F]/g, '_').trim();
  return sanitized.length > 0 ? sanitized : '未命名棋谱';
}

function checksum(algorithm: 'sha1' | 'sha256', content: string): string {
  return `${algorithm}:${createHash(algorithm).update(content).digest('hex')}`;
}

function normalizePath(path: string): string {
  return path.split(sep).join('/');
}
