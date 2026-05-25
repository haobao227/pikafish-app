import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { describe, expect, test } from 'vitest';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', '..');

describe('monitoring and log rotation deployment files', () => {
  test('documents log rotation, metrics, and alert commands', async () => {
    const logrotate = await readFile(
      path.join(repoRoot, 'server/deploy/logrotate/pikafish-analysis'),
      'utf8'
    );
    const docs = await readFile(
      path.join(repoRoot, 'docs/deployment/monitoring-alerting.md'),
      'utf8'
    );

    expect(logrotate).toContain('/opt/pikafish_app/server/logs/*.log');
    expect(logrotate).toContain('rotate 14');
    expect(logrotate).toContain('compress');
    expect(logrotate).toContain('copytruncate');
    expect(docs).toContain('/metrics');
    expect(docs).toContain('npm run build');
    expect(docs).toContain('deploy:alert-check');
    expect(docs).toContain('ALERT_STATE_FILE');
    expect(docs).toContain('ALERT_ENGINE_QUEUE_WARN');
    expect(docs).toContain('pikafish-alert-check.timer');
    expect(docs).toContain('pikafish-alert-check.cron');
    expect(docs).toContain('pm2-logrotate');
    expect(docs).toContain('journalctl');
    expect(docs).toContain('logrotate');
  });
});
