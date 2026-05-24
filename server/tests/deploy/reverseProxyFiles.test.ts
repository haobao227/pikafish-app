import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { describe, expect, test } from 'vitest';

import { loadEnv } from '../../src/config/env.js';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', '..');

describe('reverse proxy deployment files', () => {
  test('provides an nginx HTTPS websocket proxy template', async () => {
    const file = await readText('server/deploy/nginx/pikafish-analysis.conf');

    expect(file).toContain('server_name your-domain.example.com');
    expect(file).toContain('proxy_pass http://127.0.0.1:8787');
    expect(file).toContain('proxy_http_version 1.1');
    expect(file).toContain('proxy_set_header Upgrade $http_upgrade');
    expect(file).toContain('proxy_set_header Connection $connection_upgrade');
    expect(file).toContain('ssl_certificate /etc/letsencrypt/live/your-domain.example.com/fullchain.pem');
  });

  test('provides a caddy HTTPS websocket proxy template', async () => {
    const file = await readText('server/deploy/caddy/Caddyfile');

    expect(file).toContain('your-domain.example.com');
    expect(file).toContain('reverse_proxy 127.0.0.1:8787');
    expect(file).toContain('encode zstd gzip');
  });

  test('documents DNS, firewall, app settings, and probe flow', async () => {
    const file = await readText('docs/deployment/reverse-proxy-wss.md');

    expect(file).toContain('DNS');
    expect(file).toContain('80/443');
    expect(file).toContain('wss://your-domain.example.com');
    expect(file).toContain('HOST=127.0.0.1');
    expect(file).toContain('SERVER_BASE_URL=https://your-domain.example.com npm run deploy:probe');
  });

  test('allows binding the server to loopback for reverse proxy deployments', () => {
    expect(loadEnv({ HOST: '127.0.0.1' })).toMatchObject({
      HOST: '127.0.0.1'
    });
  });

  test('treats an empty host setting as unset for copied env examples', () => {
    expect(loadEnv({ HOST: '' }).HOST).toBeUndefined();
  });
});

async function readText(relativePath: string): Promise<string> {
  return await readFile(path.join(repoRoot, relativePath), 'utf8');
}
