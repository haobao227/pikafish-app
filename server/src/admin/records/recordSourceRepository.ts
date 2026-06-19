import { createHash } from 'node:crypto';
import { mkdir, readFile, readdir, rm, stat, writeFile } from 'node:fs/promises';
import { basename, isAbsolute, join, resolve, sep } from 'node:path';

import { z } from 'zod';

import {
  defaultSourceRecordMetadata,
  loadSourceRecordMetadata,
  saveSourceRecordMetadata,
  sourceRecordKey,
  type SourceRecordMetadataFile
} from '../../records/import/onlineRecordSourceMetadata.js';

export interface AdminRecordCategory {
  id: string;
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
  published: boolean;
}

export interface CreateCategoryInput {
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
  published?: boolean;
}

export interface UploadedSourceInfo {
  fileName: string;
  title: string;
  sizeBytes: number;
  sortOrder: number;
  published: boolean;
}

export interface UpdateSourceInput {
  title?: string;
  sortOrder?: number;
  published?: boolean;
}

const configSchema = z.object({
  version: z.literal(1),
  categories: z.array(
    z.object({
      id: z.string().min(1),
      title: z.string().min(1),
      sourceDir: z.string().min(1),
      sortOrder: z.number().int(),
      accessTier: z.string().min(1),
      entitlementKey: z.string().min(1).nullable(),
      locked: z.boolean(),
      published: z.boolean().default(true)
    })
  )
});

type AdminImportConfig = z.infer<typeof configSchema>;

export class RecordSourceRepository {
  constructor(private readonly importRoot: string) {}

  async listCategories(): Promise<AdminRecordCategory[]> {
    const config = await this.loadConfig();
    return [...config.categories].sort((left, right) => left.sortOrder - right.sortOrder);
  }

  async createCategory(input: CreateCategoryInput): Promise<AdminRecordCategory> {
    this.assertSourceDir(input.sourceDir);
    const config = await this.loadConfig();
    const category: AdminRecordCategory = {
      id: createCategoryId(input.title),
      ...input,
      published: input.published ?? true
    };

    if (config.categories.some((item) => item.id === category.id)) {
      throw new Error('分类 ID 已存在');
    }
    if (config.categories.some((item) => item.sourceDir === input.sourceDir)) {
      throw new Error('分类目录已存在');
    }

    await mkdir(this.sourceDirPath(input.sourceDir), { recursive: true });
    await this.saveConfig({ version: 1, categories: [...config.categories, category] });

    return category;
  }

  async updateCategory(
    categoryId: string,
    patch: Partial<
      Pick<
        AdminRecordCategory,
        'title' | 'sortOrder' | 'accessTier' | 'entitlementKey' | 'locked' | 'published'
      >
    >
  ): Promise<AdminRecordCategory> {
    const config = await this.loadConfig();
    const index = config.categories.findIndex((item) => item.id === categoryId);
    if (index < 0) {
      throw new Error('分类不存在');
    }

    const current = config.categories[index];
    const nextCategory: AdminRecordCategory = { ...current, ...patch };
    const categories = [...config.categories];
    categories[index] = nextCategory;
    await this.saveConfig({ version: 1, categories });

    return nextCategory;
  }

  async deleteCategory(categoryId: string): Promise<void> {
    const config = await this.loadConfig();
    const category = config.categories.find((item) => item.id === categoryId);
    if (!category) {
      throw new Error('分类不存在');
    }

    const files = await this.listSourceFiles(categoryId);
    if (files.length > 0) {
      throw new Error('分类下仍有棋谱，不能删除');
    }

    await this.saveConfig({
      version: 1,
      categories: config.categories.filter((item) => item.id !== categoryId)
    });
  }

  async listSourceFiles(categoryId: string): Promise<UploadedSourceInfo[]> {
    const category = await this.requireCategory(categoryId);
    const dir = this.sourceDirPath(category.sourceDir);
    await mkdir(dir, { recursive: true });
    const entries = await readdir(dir, { withFileTypes: true });
    const metadataFile = await loadSourceRecordMetadata(this.importRoot);

    const files = entries
      .filter((entry) => entry.isFile() && entry.name.toLowerCase().endsWith('.cbf'))
      .sort((left, right) => left.name.localeCompare(right.name, 'zh-Hans-CN'));

    return Promise.all(
      files.map(async (entry, index) => {
        const info = await stat(join(dir, entry.name));
        const metadata =
          metadataFile.records[sourceRecordKey(category.sourceDir, entry.name)] ??
          defaultSourceRecordMetadata({ fileName: entry.name, sortOrder: (index + 1) * 10 });
        return {
          fileName: entry.name,
          title: this.sourceTitle(entry.name, metadata.title),
          sizeBytes: info.size,
          sortOrder: metadata.sortOrder,
          published: metadata.published
        };
      })
    );
  }

  async writeCbfSource(
    categoryId: string,
    fileName: string,
    content: string
  ): Promise<UploadedSourceInfo> {
    if (!fileName.toLowerCase().endsWith('.cbf')) {
      throw new Error('只允许上传 .cbf 文件');
    }

    const safeName = this.safeSourceFileName(fileName);

    const category = await this.requireCategory(categoryId);
    const dir = this.sourceDirPath(category.sourceDir);
    await mkdir(dir, { recursive: true });
    const metadataFile = await loadSourceRecordMetadata(this.importRoot);
    const key = sourceRecordKey(category.sourceDir, safeName);
    const metadata =
      metadataFile.records[key] ??
      defaultSourceRecordMetadata({
        fileName: safeName,
        sortOrder: (await this.nextSourceSortOrder(category.sourceDir, metadataFile))
      });
    await writeFile(join(dir, safeName), content, 'utf8');
    if (!metadataFile.records[key]) {
      await saveSourceRecordMetadata(this.importRoot, {
        version: 1,
        records: { ...metadataFile.records, [key]: metadata }
      });
    }

    return {
      fileName: safeName,
      title: this.sourceTitle(safeName, metadata.title),
      sizeBytes: Buffer.byteLength(content, 'utf8'),
      sortOrder: metadata.sortOrder,
      published: metadata.published
    };
  }

  async deleteCbfSource(categoryId: string, fileName: string): Promise<void> {
    const category = await this.requireCategory(categoryId);
    const safeName = this.safeSourceFileName(fileName);
    await rm(join(this.sourceDirPath(category.sourceDir), safeName), { force: true });

    const metadataFile = await loadSourceRecordMetadata(this.importRoot);
    const key = sourceRecordKey(category.sourceDir, safeName);
    const { [key]: _deleted, ...records } = metadataFile.records;
    await saveSourceRecordMetadata(this.importRoot, { version: 1, records });
  }

  async updateCbfSource(
    categoryId: string,
    fileName: string,
    patch: UpdateSourceInput
  ): Promise<UploadedSourceInfo> {
    const safeName = this.safeSourceFileName(fileName);
    const category = await this.requireCategory(categoryId);
    const sources = await this.listSourceFiles(categoryId);
    const current = sources.find((source) => source.fileName === safeName);
    if (!current) {
      throw new Error('婧愭枃浠朵笉瀛樺湪');
    }

    const metadataFile = await loadSourceRecordMetadata(this.importRoot);
    const key = sourceRecordKey(category.sourceDir, safeName);
    const metadata = metadataFile.records[key] ?? {
      title: current.title,
      sortOrder: current.sortOrder,
      published: current.published
    };
    const trimmedTitle = patch.title?.trim();
    const nextMetadata = {
      title: trimmedTitle ? trimmedTitle : metadata.title,
      sortOrder: patch.sortOrder ?? metadata.sortOrder,
      published: patch.published ?? metadata.published
    };

    await saveSourceRecordMetadata(this.importRoot, {
      version: 1,
      records: { ...metadataFile.records, [key]: nextMetadata }
    });

    return {
      fileName: safeName,
      title: this.sourceTitle(safeName, nextMetadata.title),
      sizeBytes: current.sizeBytes,
      sortOrder: nextMetadata.sortOrder,
      published: nextMetadata.published
    };
  }

  private async loadConfig(): Promise<AdminImportConfig> {
    const configPath = resolve(this.importRoot, 'categories.json');

    try {
      const config = configSchema.parse(JSON.parse(await readFile(configPath, 'utf8')));
      for (const category of config.categories) {
        this.assertSourceDir(category.sourceDir);
      }
      return config;
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
        return { version: 1, categories: [] };
      }
      throw error;
    }
  }

  private async saveConfig(config: AdminImportConfig): Promise<void> {
    await mkdir(this.importRoot, { recursive: true });
    await writeFile(
      resolve(this.importRoot, 'categories.json'),
      `${JSON.stringify(config, null, 2)}\n`,
      'utf8'
    );
  }

  private async requireCategory(categoryId: string): Promise<AdminRecordCategory> {
    const category = (await this.listCategories()).find((item) => item.id === categoryId);
    if (!category) {
      throw new Error('分类不存在');
    }

    return category;
  }

  private sourceDirPath(sourceDir: string): string {
    return resolve(this.importRoot, 'sources', sourceDir);
  }

  private async nextSourceSortOrder(
    sourceDir: string,
    metadataFile: SourceRecordMetadataFile
  ): Promise<number> {
    const dir = this.sourceDirPath(sourceDir);
    const entries = await readdir(dir, { withFileTypes: true });
    const files = entries
      .filter((entry) => entry.isFile() && entry.name.toLowerCase().endsWith('.cbf'))
      .sort((left, right) => left.name.localeCompare(right.name, 'zh-Hans-CN'));
    const sortOrders = files.map((entry, index) => {
      return (
        metadataFile.records[sourceRecordKey(sourceDir, entry.name)]?.sortOrder ?? (index + 1) * 10
      );
    });
    const maxSortOrder = Math.max(0, ...sortOrders);
    return maxSortOrder + 10;
  }

  private sourceTitle(fileName: string, title: string | null): string {
    return title ?? defaultSourceRecordMetadata({ fileName, sortOrder: 0 }).title ?? fileName;
  }

  private safeSourceFileName(fileName: string): string {
    if (/[\\/]/.test(fileName)) {
      throw new Error('File name cannot include path separators');
    }

    const safeName = basename(fileName);
    if (safeName !== fileName) {
      throw new Error('File name cannot include path separators');
    }
    return safeName;
  }

  private assertSourceDir(sourceDir: string): void {
    const sourcesRoot = resolve(this.importRoot, 'sources');
    const sourcePath = resolve(sourcesRoot, sourceDir);

    if (
      isAbsolute(sourceDir) ||
      /[\\/]$/.test(sourceDir) ||
      /[\\/]{2,}/.test(sourceDir) ||
      sourceDir.split(/[\\/]/).some((part) => part.length === 0) ||
      sourceDir.split(/[\\/]+/).includes('..') ||
      (sourcePath !== sourcesRoot && !sourcePath.startsWith(`${sourcesRoot}${sep}`))
    ) {
      throw new Error('分类目录必须位于 sources 目录内');
    }
  }
}

export function createCategoryId(title: string): string {
  const suffix = createHash('sha1').update(title).digest('hex').slice(0, 8);
  return `cat-${suffix}`;
}
