export interface AdminCategory {
  id: string;
  title: string;
  sourceDir: string;
  sortOrder: number;
  accessTier: string;
  entitlementKey: string | null;
  locked: boolean;
  sourceRecordCount?: number;
  publishedRecordCount?: number;
}

export interface AdminOverview {
  categoryCount: number;
  recordCount: number;
  lastImport: unknown | null;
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
