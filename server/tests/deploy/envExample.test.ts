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
    expect(file).toContain('# 告警：活跃连接数达到该值时告警');
    expect(file).toContain('ALERT_ACTIVE_CONNECTIONS_WARN=30');
    expect(file).toContain('# 告警：活跃引擎数达到该值时告警');
    expect(file).toContain('ALERT_ENGINE_ACTIVE_WARN=3');
    expect(file).toContain('# 告警：引擎排队人数达到该值时告警');
    expect(file).toContain('ALERT_ENGINE_QUEUE_WARN=5');
    expect(file).toContain('# 告警：引擎拒绝次数达到该值时告警');
    expect(file).toContain('ALERT_ENGINE_REJECTED_WARN=1');
    expect(file).toContain('# 告警状态文件');
    expect(file).toContain('ALERT_STATE_FILE=logs/alert-state.json');
  });
});
