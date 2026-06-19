import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';

import { AdminAuditLog } from '../adminAuditLog.js';
import {
  publishOnlineRecords,
  type PublishOnlineRecordsResult
} from '../../records/import/onlineRecordPublisher.js';
import {
  RecordSourceRepository,
  type AdminRecordCategory,
  type CreateCategoryInput,
  type UpdateSourceInput,
  type UploadedSourceInfo
} from './recordSourceRepository.js';

export interface RecordAdminServiceOptions {
  importRoot: string;
  outputRoot: string;
  adminDataRoot: string;
  now?: () => Date;
}

export interface UploadCbfInput {
  fileName: string;
  contentBase64: string;
}

export interface LastImportResult {
  time: string;
  result: PublishOnlineRecordsResult;
}

const maxUploadBytes = 5 * 1024 * 1024;

export class RecordAdminService {
  private readonly importRoot: string;
  private readonly outputRoot: string;
  private readonly adminDataRoot: string;
  private readonly now: () => Date;
  private readonly repository: RecordSourceRepository;
  private readonly audit: AdminAuditLog;

  constructor(options: RecordAdminServiceOptions) {
    this.importRoot = options.importRoot;
    this.outputRoot = options.outputRoot;
    this.adminDataRoot = options.adminDataRoot;
    this.now = options.now ?? (() => new Date());
    this.repository = new RecordSourceRepository(this.importRoot);
    this.audit = new AdminAuditLog(this.adminDataRoot);
  }

  listCategories(): Promise<AdminRecordCategory[]> {
    return this.repository.listCategories();
  }

  createCategory(input: CreateCategoryInput): Promise<AdminRecordCategory> {
    return this.repository.createCategory(input);
  }

  updateCategory(
    categoryId: string,
    patch: Partial<
      Pick<
        AdminRecordCategory,
        'title' | 'sortOrder' | 'accessTier' | 'entitlementKey' | 'locked' | 'published'
      >
    >
  ): Promise<AdminRecordCategory> {
    return this.repository.updateCategory(categoryId, patch);
  }

  deleteCategory(categoryId: string): Promise<void> {
    return this.repository.deleteCategory(categoryId);
  }

  listSources(categoryId: string): Promise<UploadedSourceInfo[]> {
    return this.repository.listSourceFiles(categoryId);
  }

  async uploadCbf(categoryId: string, input: UploadCbfInput): Promise<UploadedSourceInfo> {
    const contentBuffer = Buffer.from(input.contentBase64, 'base64');
    if (contentBuffer.length > maxUploadBytes) {
      throw new Error('文件超过 5 MB 限制');
    }

    return this.repository.writeCbfSource(categoryId, input.fileName, contentBuffer.toString('utf8'));
  }

  deleteSource(categoryId: string, fileName: string): Promise<void> {
    return this.repository.deleteCbfSource(categoryId, fileName);
  }

  updateSource(
    categoryId: string,
    fileName: string,
    patch: UpdateSourceInput
  ): Promise<UploadedSourceInfo> {
    return this.repository.updateCbfSource(categoryId, fileName, patch);
  }

  async publish(): Promise<PublishOnlineRecordsResult> {
    const publishedAt = this.now();
    const result = await publishOnlineRecords({
      importRoot: this.importRoot,
      outputRoot: this.outputRoot,
      now: publishedAt
    });

    await this.writeLastImportResult({ time: publishedAt.toISOString(), result });
    await this.audit.write({
      time: publishedAt.toISOString(),
      action: 'record.publish',
      target: 'online-records',
      ok: result.failureCount === 0,
      message: `success=${result.successCount}, failure=${result.failureCount}`
    });

    return result;
  }

  private async writeLastImportResult(result: LastImportResult): Promise<void> {
    const filePath = resolve(this.adminDataRoot, 'last-import-result.json');
    await mkdir(dirname(filePath), { recursive: true });
    await writeFile(filePath, `${JSON.stringify(result, null, 2)}\n`, 'utf8');
  }
}
