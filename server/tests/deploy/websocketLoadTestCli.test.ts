import { describe, expect, test } from 'vitest';

import { parseWebSocketLoadTestCliOptions } from '../../src/deploy/websocketLoadTestCli.js';

describe('websocket load test CLI options', () => {
  test('parses explicit websocket URL and user key options', () => {
    const options = parseWebSocketLoadTestCliOptions(
      [
        '--url',
        'ws://example.com/ws',
        '--user-key',
        'pk_live_test',
        '--clients',
        '4',
        '--target-depth',
        '9',
        '--multipv',
        '3',
        '--timeout-ms',
        '12000',
        '--stagger-ms',
        '100'
      ],
      {}
    );

    expect(options).toMatchObject({
      url: 'ws://example.com/ws',
      auth: { field: 'userKey', value: 'pk_live_test' },
      clients: 4,
      targetDepth: 9,
      multipv: 3,
      clientTimeoutMs: 12000,
      staggerMs: 100
    });
  });

  test('converts SERVER_BASE_URL to websocket URL and falls back to access key', () => {
    const options = parseWebSocketLoadTestCliOptions([], {
      SERVER_BASE_URL: 'http://127.0.0.1:8787',
      ACCESS_KEY: 'legacy-key'
    });

    expect(options.url).toBe('ws://127.0.0.1:8787/ws');
    expect(options.auth).toEqual({ field: 'accessKey', value: 'legacy-key' });
  });

  test('rejects invalid numeric arguments', () => {
    expect(() => parseWebSocketLoadTestCliOptions(['--clients', '0'], {})).toThrow(
      '--clients must be a positive integer'
    );
    expect(() => parseWebSocketLoadTestCliOptions(['--multipv', '7'], {})).toThrow(
      '--multipv must be 1 through 6'
    );
  });
});
