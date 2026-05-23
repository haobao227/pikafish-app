import { afterEach, describe, expect, test, vi } from 'vitest';

import { logger } from '../src/utils/logger.js';

describe('logger', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  test('redacts sensitive metadata keys recursively', () => {
    const consoleLog = vi.spyOn(console, 'log').mockImplementation(() => undefined);

    logger.info('received request', {
      accessKey: 'abc123',
      nested: {
        authorization: 'Bearer token',
        safe: 'visible',
        list: [{ password: 'hunter2' }, { token: 'session-token' }]
      }
    });

    const line = consoleLog.mock.calls[0]?.[0] ?? '';

    expect(line).toContain('received request');
    expect(line).toContain('"safe":"visible"');
    expect(line).toContain('"accessKey":"[REDACTED]"');
    expect(line).toContain('"authorization":"[REDACTED]"');
    expect(line).toContain('"password":"[REDACTED]"');
    expect(line).toContain('"token":"[REDACTED]"');
    expect(line).not.toContain('abc123');
    expect(line).not.toContain('Bearer token');
    expect(line).not.toContain('hunter2');
    expect(line).not.toContain('session-token');
  });

  test('redacts sensitive enumerable properties on non-plain objects', () => {
    const consoleError = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const err = new Error('failed to authenticate') as Error & { password: string; token: string };
    err.password = 'leak-me';
    err.token = 'session-token';

    logger.error('request failed', { err });

    const line = consoleError.mock.calls[0]?.[0] ?? '';

    expect(line).toContain('request failed');
    expect(line).toContain('"password":"[REDACTED]"');
    expect(line).toContain('"token":"[REDACTED]"');
    expect(line).not.toContain('leak-me');
    expect(line).not.toContain('session-token');
  });

  test('handles metadata that cannot be stringified', () => {
    const consoleLog = vi.spyOn(console, 'log').mockImplementation(() => undefined);

    logger.info('bigint metadata', { count: 1n });

    const line = consoleLog.mock.calls[0]?.[0] ?? '';

    expect(line).toContain('bigint metadata');
    expect(line).toContain('[metadata unavailable]');
  });
});
