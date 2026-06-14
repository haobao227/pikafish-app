export interface AdminHeaderReader {
  get(name: string): string | null;
}

export interface AdminIdentity {
  name: 'admin';
}

export type AdminAuthResult =
  | {
      ok: true;
      admin: AdminIdentity;
    }
  | {
      ok: false;
      code: 'ADMIN_UNAUTHORIZED';
      message: string;
    };

export function authenticateAdminRequest(
  headers: AdminHeaderReader,
  adminToken: string
): AdminAuthResult {
  if (headers.get('x-admin-token') !== adminToken) {
    return {
      ok: false,
      code: 'ADMIN_UNAUTHORIZED',
      message: '管理员 Token 无效'
    };
  }

  return {
    ok: true,
    admin: { name: 'admin' }
  };
}
