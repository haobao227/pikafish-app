import { spawn } from 'node:child_process';
import { createServer, type IncomingMessage, type ServerResponse } from 'node:http';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { afterEach, describe, expect, test, vi } from 'vitest';

import { verifyAndroidRelease } from '../../src/appRelease/verifyAndroidReleaseCli.js';

const require = createRequire(import.meta.url);
const tsxCliPath = require.resolve('tsx/cli');
const serverRoot = fileURLToPath(new URL('../../', import.meta.url));
const cliPath = join(serverRoot, 'src', 'appRelease', 'verifyAndroidReleaseCli.ts');

const servers: TestServer[] = [];

const validRelease = {
  platform: 'android',
  versionName: '0.2.0',
  versionCode: 20,
  apkUrl: '',
  apkSizeBytes: 123456,
  publishedAt: '2026-06-26T20:00:00.000+08:00',
  forceUpdate: false,
  releaseNotes: ['Release verification']
};

afterEach(async () => {
  await Promise.all(servers.splice(0).map((server) => server.close()));
  vi.restoreAllMocks();
});

describe('verifyAndroidRelease', () => {
  test('returns release details when endpoint payload and APK HEAD are reachable', async () => {
    const app = await startReleaseServer();

    const result = await verifyAndroidRelease({
      releaseEndpoint: app.url('/release'),
      minimumVersionCode: 19
    });

    expect(result).toEqual({
      versionName: '0.2.0',
      versionCode: 20,
      apkUrl: app.url('/downloads/pikafish.apk'),
      apkReachable: true
    });
  });

  test('fails when versionCode is not greater than the minimum version code', async () => {
    const app = await startReleaseServer();

    await expect(
      verifyAndroidRelease({
        releaseEndpoint: app.url('/release'),
        minimumVersionCode: 20
      })
    ).rejects.toThrow('Release versionCode 20 must be greater than minimum 20');
  });

  test('fails with a clear error when the APK HEAD request is not ok', async () => {
    const app = await startReleaseServer({ apkStatus: 404 });

    await expect(
      verifyAndroidRelease({
        releaseEndpoint: app.url('/release')
      })
    ).rejects.toThrow(`APK URL is not reachable: ${app.url('/downloads/pikafish.apk')} returned 404`);
  });

  test('wraps release endpoint network failures with request context', async () => {
    const endpoint = 'https://download.example.test/android/latest';
    vi.spyOn(globalThis, 'fetch').mockRejectedValueOnce(new Error('getaddrinfo ENOTFOUND'));

    await expect(
      verifyAndroidRelease({
        releaseEndpoint: endpoint
      })
    ).rejects.toThrow(
      'Release endpoint request failed: https://download.example.test/android/latest (getaddrinfo ENOTFOUND)'
    );
  });

  test('wraps APK URL network failures with request context', async () => {
    const endpoint = 'https://download.example.test/android/latest';
    const apkUrl = 'https://download.example.test/android/pikafish.apk';
    vi.spyOn(globalThis, 'fetch')
      .mockResolvedValueOnce(
        jsonResponse({
          ok: true,
          release: {
            ...validRelease,
            apkUrl
          }
        })
      )
      .mockRejectedValueOnce(new TypeError('fetch failed'));

    await expect(
      verifyAndroidRelease({
        releaseEndpoint: endpoint
      })
    ).rejects.toThrow(
      'APK URL request failed: https://download.example.test/android/pikafish.apk (fetch failed)'
    );
  });
});

describe('verifyAndroidReleaseCli', () => {
  test('exits non-zero with a clear error when --endpoint is missing', async () => {
    const result = await runCli([]);

    expect(result.exitCode).toBe(1);
    expect(result.stderr.trim()).toBe('Missing required argument: --endpoint');
  });

  test('prints release details when verification succeeds', async () => {
    const app = await startReleaseServer();

    const result = await runCli([
      '--endpoint',
      app.url('/release'),
      '--minimum-version-code',
      '19'
    ]);

    expect(result.exitCode).toBe(0);
    expect(result.stderr).toBe('');
    expect(result.stdout.trim()).toBe(
      `Android release ok: v0.2.0 (20)\nAPK: ${app.url('/downloads/pikafish.apk')}`
    );
  });

  test('rejects blank --minimum-version-code values', async () => {
    const app = await startReleaseServer();

    const result = await runCli([
      '--endpoint',
      app.url('/release'),
      '--minimum-version-code',
      '   '
    ]);

    expect(result.exitCode).toBe(1);
    expect(result.stderr.trim()).toBe('Missing value for argument: --minimum-version-code');
  });

  test('rejects exponent --minimum-version-code values', async () => {
    const app = await startReleaseServer();

    const result = await runCli([
      '--endpoint',
      app.url('/release'),
      '--minimum-version-code',
      '1e2'
    ]);

    expect(result.exitCode).toBe(1);
    expect(result.stderr.trim()).toBe(
      'Invalid value for argument: --minimum-version-code must be a non-negative decimal integer'
    );
  });

  test('rejects hexadecimal --minimum-version-code values', async () => {
    const app = await startReleaseServer();

    const result = await runCli([
      '--endpoint',
      app.url('/release'),
      '--minimum-version-code',
      '0x10'
    ]);

    expect(result.exitCode).toBe(1);
    expect(result.stderr.trim()).toBe(
      'Invalid value for argument: --minimum-version-code must be a non-negative decimal integer'
    );
  });
});

interface StartReleaseServerOptions {
  apkStatus?: number;
}

interface TestServer {
  url: (path: string) => string;
  close: () => Promise<void>;
}

async function startReleaseServer(options: StartReleaseServerOptions = {}): Promise<TestServer> {
  const server = createServer((request, response) => {
    handleRequest(request, response, options);
  });

  await new Promise<void>((resolve) => {
    server.listen(0, '127.0.0.1', resolve);
  });

  const address = server.address();
  if (address === null || typeof address === 'string') {
    throw new Error('Test server did not bind to a TCP port');
  }

  const origin = `http://127.0.0.1:${address.port}`;
  const app: TestServer = {
    url: (path: string) => `${origin}${path}`,
    close: () =>
      new Promise((resolve, reject) => {
        server.close((error) => {
          if (error) {
            reject(error);
            return;
          }
          resolve();
        });
      })
  };

  servers.push(app);
  return app;
}

function handleRequest(
  request: IncomingMessage,
  response: ServerResponse,
  options: StartReleaseServerOptions
): void {
  if (request.url === '/release' && request.method === 'GET') {
    const origin = getOrigin(request);
    writeJson(response, 200, {
      ok: true,
      release: {
        ...validRelease,
        apkUrl: `${origin}/downloads/pikafish.apk`
      }
    });
    return;
  }

  if (request.url === '/downloads/pikafish.apk' && request.method === 'HEAD') {
    response.writeHead(options.apkStatus ?? 200);
    response.end();
    return;
  }

  response.writeHead(404);
  response.end();
}

function getOrigin(request: IncomingMessage): string {
  return `http://${request.headers.host}`;
}

function writeJson(response: ServerResponse, statusCode: number, payload: unknown): void {
  response.writeHead(statusCode, { 'content-type': 'application/json' });
  response.end(JSON.stringify(payload));
}

function jsonResponse(payload: unknown): Response {
  return new Response(JSON.stringify(payload), {
    status: 200,
    headers: {
      'content-type': 'application/json'
    }
  });
}

function runCli(args: string[]): Promise<{ exitCode: number | null; stdout: string; stderr: string }> {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [tsxCliPath, cliPath, ...args], {
      cwd: serverRoot,
      stdio: ['ignore', 'pipe', 'pipe']
    });

    let stdout = '';
    let stderr = '';

    child.stdout.setEncoding('utf8');
    child.stdout.on('data', (chunk: string) => {
      stdout += chunk;
    });

    child.stderr.setEncoding('utf8');
    child.stderr.on('data', (chunk: string) => {
      stderr += chunk;
    });

    child.on('error', reject);
    child.on('close', (exitCode) => {
      resolve({ exitCode, stdout, stderr });
    });
  });
}
