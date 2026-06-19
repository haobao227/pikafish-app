export interface AdminCategory {
  id: string;
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
  published: boolean;
  sourceRecordCount?: number;
  publishedRecordCount?: number;
}

export interface AdminOverview {
  categoryCount: number;
  recordCount: number;
  lastImport: unknown | null;
}

export interface CreateCategoryInput {
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
}

export interface UpdateCategoryInput {
  title?: string;
  sourceDir?: string;
  sortOrder?: number;
  accessTier?: string;
  entitlementKey?: string | null;
  locked?: boolean;
  published?: boolean;
}

export interface AdminSourceRecord {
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

export interface PublishResult {
  categoryCount: number;
  successCount: number;
  failureCount: number;
  failures: Array<{ sourcePath: string; message: string }>;
}

export interface EntitlementDefinition {
  key: string;
  title: string;
  description: string;
}

export interface AccessKeyRecord {
  id: string;
  label: string;
  status: 'active' | 'disabled';
  entitlements: string[];
  expiresAt: string | null;
  createdAt: string;
  updatedAt: string;
  lastUsedAt: string | null;
  note: string;
}

export interface AccessKeyList extends Record<string, unknown> {
  keys: AccessKeyRecord[];
  entitlements: EntitlementDefinition[];
}

export interface CreateAccessKeyInput {
  label: string;
  entitlements: string[];
  expiresAt: string | null;
  note: string;
}

export interface UpdateAccessKeyInput {
  label?: string;
  status?: 'active' | 'disabled';
  entitlements?: string[];
  expiresAt?: string | null;
  note?: string;
}

export class AdminApiError extends Error {
  constructor(
    readonly code: string,
    message: string
  ) {
    super(message);
  }
}

interface AdminSuccessBody {
  ok: true;
  [key: string]: unknown;
}

interface AdminErrorBody {
  ok: false;
  code?: string;
  message?: string;
}

export class AdminApi {
  constructor(private readonly getToken: () => string) {}

  async me(): Promise<{ name: string }> {
    const body = await this.request<{ admin: { name: string } }>('/api/admin/me');
    return body.admin;
  }

  async overview(): Promise<AdminOverview> {
    const body = await this.request<{ overview: AdminOverview }>('/api/admin/overview');
    return body.overview;
  }

  async listCategories(): Promise<AdminCategory[]> {
    const body = await this.request<{ categories: AdminCategory[] }>('/api/admin/records/categories');
    return body.categories;
  }

  async createCategory(input: CreateCategoryInput): Promise<AdminCategory> {
    const body = await this.request<{ category: AdminCategory }>('/api/admin/records/categories', {
      method: 'POST',
      body: JSON.stringify(input)
    });
    return body.category;
  }

  async updateCategory(categoryId: string, input: UpdateCategoryInput): Promise<AdminCategory> {
    const body = await this.request<{ category: AdminCategory }>(
      `/api/admin/records/categories/${encodeURIComponent(categoryId)}`,
      {
        method: 'PATCH',
        body: JSON.stringify(input)
      }
    );
    return body.category;
  }

  async deleteCategory(categoryId: string): Promise<void> {
    await this.request(`/api/admin/records/categories/${encodeURIComponent(categoryId)}`, {
      method: 'DELETE'
    });
  }

  async listSources(categoryId: string): Promise<AdminSourceRecord[]> {
    const body = await this.request<{ sources: AdminSourceRecord[] }>(
      `/api/admin/records/categories/${encodeURIComponent(categoryId)}/sources`
    );
    return body.sources;
  }

  async uploadCbf(categoryId: string, file: File): Promise<AdminSourceRecord> {
    const bytes = new Uint8Array(await file.arrayBuffer());
    const body = await this.request<{ source: AdminSourceRecord }>(
      `/api/admin/records/categories/${encodeURIComponent(categoryId)}/uploads`,
      {
        method: 'POST',
        body: JSON.stringify({
          fileName: file.name,
          contentBase64: bytesToBase64(bytes)
        })
      }
    );
    return body.source;
  }

  async updateSource(
    categoryId: string,
    fileName: string,
    input: UpdateSourceInput
  ): Promise<AdminSourceRecord> {
    const body = await this.request<{ source: AdminSourceRecord }>(
      `/api/admin/records/categories/${encodeURIComponent(categoryId)}/sources/${encodeURIComponent(fileName)}`,
      {
        method: 'PATCH',
        body: JSON.stringify(input)
      }
    );
    return body.source;
  }

  async deleteSource(categoryId: string, fileName: string): Promise<void> {
    await this.request(
      `/api/admin/records/categories/${encodeURIComponent(categoryId)}/sources/${encodeURIComponent(fileName)}`,
      {
        method: 'DELETE'
      }
    );
  }

  async publishRecords(): Promise<PublishResult> {
    const body = await this.request<{ result: PublishResult }>('/api/admin/records/publish', {
      method: 'POST',
      body: JSON.stringify({})
    });
    return body.result;
  }

  async listAccessKeys(): Promise<AccessKeyList> {
    return this.request<AccessKeyList>('/api/admin/access-keys');
  }

  async createAccessKey(input: CreateAccessKeyInput): Promise<{ key: AccessKeyRecord; secret: string }> {
    return this.request<{ key: AccessKeyRecord; secret: string }>('/api/admin/access-keys', {
      method: 'POST',
      body: JSON.stringify(input)
    });
  }

  async updateAccessKey(keyId: string, input: UpdateAccessKeyInput): Promise<AccessKeyRecord> {
    const body = await this.request<{ key: AccessKeyRecord }>(
      `/api/admin/access-keys/${encodeURIComponent(keyId)}`,
      {
        method: 'PATCH',
        body: JSON.stringify(input)
      }
    );
    return body.key;
  }

  async deleteAccessKey(keyId: string): Promise<void> {
    await this.request(`/api/admin/access-keys/${encodeURIComponent(keyId)}`, {
      method: 'DELETE'
    });
  }

  private async request<T extends Record<string, unknown>>(
    path: string,
    init: RequestInit = {}
  ): Promise<T> {
    const response = await fetch(path, {
      ...init,
      headers: {
        'content-type': 'application/json',
        'x-admin-token': this.getToken(),
        ...init.headers
      }
    });

    const body = (await response.json().catch(() => ({
      ok: false,
      code: 'ADMIN_BAD_RESPONSE',
      message: '服务端返回格式不正确'
    }))) as AdminSuccessBody | AdminErrorBody;

    if (!response.ok || body.ok === false) {
      const errorBody: Partial<AdminErrorBody> = body.ok === false ? body : {};
      throw new AdminApiError(
        typeof errorBody.code === 'string' ? errorBody.code : 'ADMIN_REQUEST_FAILED',
        typeof errorBody.message === 'string' ? errorBody.message : '请求失败'
      );
    }

    return body as unknown as T;
  }
}

export function bytesToBase64(bytes: Uint8Array): string {
  let binary = '';
  const chunkSize = 0x8000;

  for (let index = 0; index < bytes.length; index += chunkSize) {
    const chunk = bytes.subarray(index, index + chunkSize);
    binary += String.fromCharCode(...chunk);
  }

  return btoa(binary);
}
