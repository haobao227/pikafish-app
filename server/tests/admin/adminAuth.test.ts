import { describe, expect, test } from 'vitest';

import { authenticateAdminRequest } from '../../src/admin/adminAuth.js';

describe('admin auth', () => {
  test('rejects missing admin token', () => {
    const request = new Request('http://localhost/api/admin/me');

    expect(authenticateAdminRequest(request.headers, 'secret-admin')).toEqual({
      ok: false,
      code: 'ADMIN_UNAUTHORIZED',
      message: '管理员 Token 无效'
    });
  });

  test('rejects wrong admin token', () => {
    const request = new Request('http://localhost/api/admin/me', {
      headers: { 'x-admin-token': 'wrong' }
    });

    expect(authenticateAdminRequest(request.headers, 'secret-admin')).toEqual({
      ok: false,
      code: 'ADMIN_UNAUTHORIZED',
      message: '管理员 Token 无效'
    });
  });

  test('accepts correct admin token', () => {
    const request = new Request('http://localhost/api/admin/me', {
      headers: { 'x-admin-token': 'secret-admin' }
    });

    expect(authenticateAdminRequest(request.headers, 'secret-admin')).toEqual({
      ok: true,
      admin: { name: 'admin' }
    });
  });
});
