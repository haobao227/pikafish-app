import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

import { OnlineRecordCatalog } from '../../records/onlineRecordCatalog.js';

export interface AdminOverview {
  categoryCount: number;
  recordCount: number;
  lastImport: unknown | null;
}

export class AdminOverviewService {
  constructor(
    private readonly outputRoot: string,
    private readonly adminDataRoot: string
  ) {}

  async getOverview(): Promise<AdminOverview> {
    const catalog = new OnlineRecordCatalog(this.outputRoot);
    const categories = await catalog.listCategories().catch(() => []);
    const recordCount = categories.reduce((sum, category) => sum + category.recordCount, 0);
    const lastImport = await this.loadLastImport();

    return {
      categoryCount: categories.length,
      recordCount,
      lastImport
    };
  }

  private async loadLastImport(): Promise<unknown | null> {
    try {
      return JSON.parse(
        await readFile(resolve(this.adminDataRoot, 'last-import-result.json'), 'utf8')
      );
    } catch {
      return null;
    }
  }
}
