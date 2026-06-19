import { mkdir } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { AccessKeyRepository } from '../../src/auth/accessKeyRepository.js';
import { hashAccessKeySecret } from '../../src/auth/accessKeySecrets.js';
import { AccessKeyService } from '../../src/auth/accessKeyService.js';

describe('AccessKeyService', () => {
  test('validates active keys and checks entitlements', async () => {
    const repo = new AccessKeyRepository(await makeRoot());
    const service = new AccessKeyService({
      repository: repo,
      now: () => new Date('2026-06-19T00:00:00.000Z')
    });
    await repo.save({
      version: 1,
      keys: [
        {
          id: 'key_demo',
          label: '测试用户',
          secretHash: hashAccessKeySecret('pk_live_TEST'),
          status: 'active',
          entitlements: ['online_engine'],
          expiresAt: null,
          createdAt: '2026-06-18T00:00:00.000Z',
          updatedAt: '2026-06-18T00:00:00.000Z',
          lastUsedAt: null,
          note: ''
        }
      ]
    });

    const result = await service.validateSecret('pk_live_TEST');

    expect(result.ok).toBe(true);
    expect(result.ok && result.identity.entitlements).toEqual(['online_engine']);
    expect(result.ok && service.hasEntitlement(result.identity, 'online_engine')).toBe(true);
    expect(result.ok && service.hasEntitlement(result.identity, 'local_engine')).toBe(false);
  });

  test('rejects disabled and expired keys', async () => {
    const repo = new AccessKeyRepository(await makeRoot());
    const service = new AccessKeyService({
      repository: repo,
      now: () => new Date('2026-06-19T00:00:00.000Z')
    });
    await repo.save({
      version: 1,
      keys: [
        {
          id: 'disabled',
          label: '禁用',
          secretHash: hashAccessKeySecret('pk_live_DISABLED'),
          status: 'disabled',
          entitlements: ['online_engine'],
          expiresAt: null,
          createdAt: '2026-06-18T00:00:00.000Z',
          updatedAt: '2026-06-18T00:00:00.000Z',
          lastUsedAt: null,
          note: ''
        },
        {
          id: 'expired',
          label: '过期',
          secretHash: hashAccessKeySecret('pk_live_EXPIRED'),
          status: 'active',
          entitlements: ['online_engine'],
          expiresAt: '2026-06-18T00:00:00.000Z',
          createdAt: '2026-06-17T00:00:00.000Z',
          updatedAt: '2026-06-17T00:00:00.000Z',
          lastUsedAt: null,
          note: ''
        }
      ]
    });

    await expect(service.validateSecret('pk_live_DISABLED')).resolves.toMatchObject({
      ok: false,
      code: 'KEY_DISABLED'
    });
    await expect(service.validateSecret('pk_live_EXPIRED')).resolves.toMatchObject({
      ok: false,
      code: 'KEY_EXPIRED'
    });
  });
});

async function makeRoot() {
  const root = join(tmpdir(), `access-key-service-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  return root;
}
