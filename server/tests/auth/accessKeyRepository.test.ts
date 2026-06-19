import { mkdir } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { describe, expect, test } from 'vitest';

import { AccessKeyRepository, defaultEntitlements } from '../../src/auth/accessKeyRepository.js';

describe('AccessKeyRepository', () => {
  test('creates an empty access key file when it does not exist', async () => {
    const root = await makeRoot();
    const repo = new AccessKeyRepository(root);

    await expect(repo.load()).resolves.toEqual({ version: 1, keys: [] });
  });

  test('saves and reloads access keys', async () => {
    const root = await makeRoot();
    const repo = new AccessKeyRepository(root);
    const now = '2026-06-19T00:00:00.000Z';

    await repo.save({
      version: 1,
      keys: [
        {
          id: 'key_demo',
          label: '测试用户',
          secretHash: 'a'.repeat(64),
          status: 'active',
          entitlements: ['online_engine', 'local_engine'],
          expiresAt: null,
          createdAt: now,
          updatedAt: now,
          lastUsedAt: null,
          note: '内部测试'
        }
      ]
    });

    const file = await repo.load();

    expect(file.keys).toHaveLength(1);
    expect(file.keys[0].label).toBe('测试用户');
  });

  test('exposes built-in entitlements', () => {
    expect(defaultEntitlements.map((item) => item.key)).toEqual([
      'online_engine',
      'local_engine',
      'records_free',
      'records_all'
    ]);
  });
});

async function makeRoot() {
  const root = join(tmpdir(), `access-keys-${Date.now()}-${Math.random()}`);
  await mkdir(root, { recursive: true });
  return root;
}
