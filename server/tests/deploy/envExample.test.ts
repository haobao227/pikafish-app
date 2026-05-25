import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { describe, expect, test } from 'vitest';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', '..');

describe('server env example', () => {
  test('documents engine capacity settings with Chinese comments', async () => {
    const file = await readFile(path.join(repoRoot, 'server/.env.example'), 'utf8');

    expect(file).toContain('# 引擎并发上限');
    expect(file).toContain('MAX_ENGINE_PROCESSES=3');
    expect(file).toContain('# 引擎排队上限');
    expect(file).toContain('MAX_ENGINE_QUEUE=20');
    expect(file).toContain('# 排队等待超时');
    expect(file).toContain('ENGINE_QUEUE_TIMEOUT_MS=15000');
  });
});
