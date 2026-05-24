import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { describe, expect, test } from 'vitest';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', '..');

describe('process supervisor deployment files', () => {
  test('provides a PM2 ecosystem file that runs the built server', async () => {
    const file = await readText('server/deploy/pm2/ecosystem.config.cjs');

    expect(file).toContain("name: 'pikafish-analysis-server'");
    expect(file).toContain("script: 'dist/index.js'");
    expect(file).toContain("exec_mode: 'fork'");
    expect(file).toContain("NODE_ENV: 'production'");
    expect(file).not.toContain('ACCESS_KEY');
  });

  test('provides a systemd unit with preflight and restart policy', async () => {
    const file = await readText('server/deploy/systemd/pikafish-analysis.service');

    expect(file).toContain('Description=Pikafish Analysis Server');
    expect(file).toContain('WorkingDirectory=/opt/pikafish_app/server');
    expect(file).toContain('EnvironmentFile=/opt/pikafish_app/server/.env');
    expect(file).toContain('ExecStartPre=/usr/bin/npm run deploy:preflight');
    expect(file).toContain('ExecStart=/usr/bin/node /opt/pikafish_app/server/dist/index.js');
    expect(file).toContain('Restart=always');
  });

  test('provides Windows scheduled task scripts for service-like startup', async () => {
    const launcher = await readText('server/deploy/windows/start-pikafish-server.ps1');
    const register = await readText('server/deploy/windows/register-scheduled-task.ps1');

    expect(launcher).toContain('npm run deploy:preflight');
    expect(launcher).toContain('node dist/index.js');
    expect(register).toContain('Register-ScheduledTask');
    expect(register).toContain('RestartCount');
    expect(register).toContain('start-pikafish-server.ps1');
  });

  test('documents supervisor choices and command flow', async () => {
    const file = await readText('docs/deployment/process-supervision.md');

    expect(file).toContain('PM2');
    expect(file).toContain('systemd');
    expect(file).toContain('Windows Task Scheduler');
    expect(file).toContain('npm run deploy:preflight');
    expect(file).toContain('npm run deploy:probe');
  });
});

async function readText(relativePath: string): Promise<string> {
  return await readFile(path.join(repoRoot, relativePath), 'utf8');
}
