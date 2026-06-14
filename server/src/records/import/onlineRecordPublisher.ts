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

interface PublishedRecord {
  category: OnlineRecordImportCategory;
  sourcePath: string;
  sourceRelativePath: string;
  sourceContent: string;
  sourceChecksum: string;
  recordId: string;
  title: string;
  version: number;
  updatedAt: string;
  pfc: PfcRecordJson;
  pfcText: string;
  publishedChecksum: string;
  sortOrder: number;
}

export async function publishOnlineRecords(
  options: PublishOnlineRecordsOptions
): Promise<PublishOnlineRecordsResult> {
  const importRoot = resolve(options.importRoot);
  const outputRoot = resolve(options.outputRoot);
  const nowText = options.now.toISOString();
  const config = await loadOnlineRecordImportConfig(importRoot);
  const previousState = await loadImportState(outputRoot);

  const records: PublishedRecord[] = [];
  const failures: Array<{ sourcePath: string; message: string }> = [];

  for (const category of config.categories) {
    const sourceRoot = resolve(importRoot, 'sources');
    const categorySourceDir = resolve(sourceRoot, category.sourceDir);
    const sourceFiles = await listCbfFiles(categorySourceDir);

    for (const [index, sourcePath] of sourceFiles.entries()) {
      try {
        records.push(
          await convertSourceFile({
            category,
            importRoot,
            sourcePath,
            previousState,
            nowText,
            sortOrder: (index + 1) * 10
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
    records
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
  sortOrder: number;
}): Promise<PublishedRecord> {
  const sourceContent = await readFile(input.sourcePath, 'utf8');
  const sourceRelativePath = normalizePath(
    relative(resolve(input.importRoot, 'sources'), input.sourcePath)
  );
  const sourceChecksum = checksum('sha256', sourceContent);
  const recordId = createRecordId(input.category.id, sourceRelativePath);
  const previousRecord = input.previousState.records[recordId];
  const version =
    previousRecord === undefined
      ? 1
      : previousRecord.sourceChecksum === sourceChecksum
        ? previousRecord.publishedVersion
        : previousRecord.publishedVersion + 1;
  const updatedAt =
    previousRecord !== undefined && previousRecord.sourceChecksum === sourceChecksum
      ? previousRecord.updatedAt
      : input.nowText;

  const cbf = parseCbf(sourceContent, basename(input.sourcePath));
  const title = cbf.name.trim() || basename(input.sourcePath, extname(input.sourcePath));
  const pfc = convertCbfToPfc(cbf, {
    recordId,
    categoryId: input.category.id,
    title,
    version,
    checksum: sourceChecksum,
    now: new Date(updatedAt)
  });
  const pfcText = `${JSON.stringify(pfc, null, 2)}\n`;

  return {
    category: input.category,
    sourcePath: input.sourcePath,
    sourceRelativePath,
    sourceContent,
    sourceChecksum,
    recordId,
    title,
    version,
    updatedAt,
    pfc,
    pfcText,
    publishedChecksum: checksum('sha256', pfcText),
    sortOrder: input.sortOrder
  };
}

async function publishOutputDirectory(input: {
  outputRoot: string;
  nowText: string;
  categories: OnlineRecordImportCategory[];
  records: PublishedRecord[];
}): Promise<void> {
  const temporaryRoot = `${input.outputRoot}.tmp-${process.pid}-${Date.now()}`;
  const backupRoot = `${input.outputRoot}.bak-${process.pid}-${Date.now()}`;

  await rm(temporaryRoot, { recursive: true, force: true });
  await mkdir(join(temporaryRoot, 'pfc'), { recursive: true });
  await mkdir(join(temporaryRoot, 'original'), { recursive: true });

  const catalog = {
    version: 1,
    updatedAt: input.nowText,
    categories: input.categories.map((category) => ({
      id: category.id,
      title: category.title,
      sortOrder: category.sortOrder,
      accessTier: category.accessTier,
      entitlementKey: category.entitlementKey,
      locked: category.locked,
      updatedAt: input.nowText
    })),
    records: input.records.map((record) => ({
      id: record.recordId,
      categoryId: record.category.id,
      title: record.title,
      fileName: `${record.title}.pfc`,
      pfcPath: `pfc/${record.recordId}.pfc`,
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
    await writeFile(join(temporaryRoot, 'pfc', `${record.recordId}.pfc`), record.pfcText);
    await writeFile(join(temporaryRoot, 'original', `${record.recordId}.cbf`), record.sourceContent);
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

async function pathExists(path: string): Promise<boolean> {
  try {
    await stat(path);
    return true;
  } catch {
    return false;
  }
}

function createRecordId(categoryId: string, sourceRelativePath: string): string {
  const categorySlug = categoryId.startsWith('cat-') ? categoryId.slice(4) : categoryId;
  const suffix = createHash('sha1')
    .update(`${categoryId}/${sourceRelativePath}`)
    .digest('hex')
    .slice(0, 8);
  return `rec-${categorySlug}-${suffix}`;
}

function checksum(algorithm: 'sha1' | 'sha256', content: string): string {
  return `${algorithm}:${createHash(algorithm).update(content).digest('hex')}`;
}

function normalizePath(path: string): string {
  return path.split(sep).join('/');
}
