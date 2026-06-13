import { readFile } from 'node:fs/promises';
import { resolve, sep } from 'node:path';

import { z } from 'zod';

const categorySchema = z.object({
  id: z.string().min(1),
  title: z.string().min(1),
  sortOrder: z.number().int(),
  accessTier: z.string().min(1),
  entitlementKey: z.string().min(1).nullable(),
  locked: z.boolean(),
  updatedAt: z.string().min(1)
});

const recordSchema = z.object({
  id: z.string().min(1),
  categoryId: z.string().min(1),
  title: z.string().min(1),
  fileName: z.string().min(1),
  pfcPath: z.string().min(1),
  version: z.number().int().positive(),
  checksum: z.string().min(1),
  sizeBytes: z.number().int().min(0),
  accessTier: z.string().min(1),
  entitlementKey: z.string().min(1).nullable(),
  locked: z.boolean(),
  sortOrder: z.number().int(),
  updatedAt: z.string().min(1)
});

const catalogSchema = z.object({
  version: z.literal(1),
  updatedAt: z.string().min(1),
  categories: z.array(categorySchema),
  records: z.array(recordSchema)
});

export type OnlineRecordCategoryDto = z.infer<typeof categorySchema> & {
  recordCount: number;
};
export type OnlineRecordSummaryDto = Omit<
  z.infer<typeof recordSchema>,
  'pfcPath' | 'sortOrder'
>;

type CatalogData = z.infer<typeof catalogSchema>;

export class OnlineRecordCatalog {
  constructor(private readonly root: string) {}

  async listCategories(): Promise<OnlineRecordCategoryDto[]> {
    const catalog = await this.loadCatalog();
    return catalog.categories
      .map((category) => ({
        ...category,
        recordCount: catalog.records.filter((record) => record.categoryId === category.id).length
      }))
      .sort((left, right) => left.sortOrder - right.sortOrder);
  }

  async listRecords(categoryId: string): Promise<OnlineRecordSummaryDto[]> {
    const catalog = await this.loadCatalog();
    if (!catalog.categories.some((category) => category.id === categoryId)) {
      throw new OnlineRecordCatalogError('category_not_found', 'Category not found');
    }

    return catalog.records
      .filter((record) => record.categoryId === categoryId)
      .sort((left, right) => left.sortOrder - right.sortOrder)
      .map(({ pfcPath, sortOrder, ...record }) => record);
  }

  async getRecord(recordId: string): Promise<OnlineRecordSummaryDto> {
    const catalog = await this.loadCatalog();
    const record = catalog.records.find((item) => item.id === recordId);
    if (!record) {
      throw new OnlineRecordCatalogError('record_not_found', 'Record not found');
    }

    const { pfcPath, sortOrder, ...summary } = record;
    return summary;
  }

  async readPfc(recordId: string): Promise<string> {
    const catalog = await this.loadCatalog();
    const record = catalog.records.find((item) => item.id === recordId);
    if (!record) {
      throw new OnlineRecordCatalogError('record_not_found', 'Record not found');
    }
    if (record.locked) {
      throw new OnlineRecordCatalogError('record_locked', 'Record is locked');
    }

    const rootPath = resolve(this.root);
    const filePath = resolve(rootPath, record.pfcPath);
    if (filePath !== rootPath && !filePath.startsWith(`${rootPath}${sep}`)) {
      throw new Error('Record file must stay inside online record root');
    }

    return readFile(filePath, 'utf8');
  }

  private async loadCatalog(): Promise<CatalogData> {
    const raw = await readFile(resolve(this.root, 'catalog.json'), 'utf8');
    const parsed = catalogSchema.parse(JSON.parse(raw));
    this.validateCatalog(parsed);
    return parsed;
  }

  private validateCatalog(catalog: CatalogData): void {
    const categoryIds = new Set<string>();
    for (const category of catalog.categories) {
      if (categoryIds.has(category.id)) {
        throw new Error(`Duplicate category id: ${category.id}`);
      }
      categoryIds.add(category.id);
    }

    const recordIds = new Set<string>();
    for (const record of catalog.records) {
      if (recordIds.has(record.id)) {
        throw new Error(`Duplicate record id: ${record.id}`);
      }
      if (!categoryIds.has(record.categoryId)) {
        throw new Error(`Missing category for record: ${record.id}`);
      }
      recordIds.add(record.id);
    }
  }
}

export class OnlineRecordCatalogError extends Error {
  constructor(
    readonly code: 'category_not_found' | 'record_not_found' | 'record_locked',
    message: string
  ) {
    super(message);
  }
}
