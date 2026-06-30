import { describe, expect, test } from 'vitest';

import { loadEnv } from '../../src/config/env.js';
import { serverMessageSchema } from '../../src/protocol/messages.js';
import { parseClientMessage } from '../../src/protocol/validate.js';

describe('client protocol messages', () => {
  test('accepts hello messages', () => {
    const message = parseClientMessage({
      type: 'hello',
      accessKey: 'local-dev-key'
    });

    expect(message).toEqual({
      type: 'hello',
      accessKey: 'local-dev-key'
    });
  });

  test('accepts start_analysis with multipv 1 to 6', () => {
    for (const multipv of [1, 2, 3, 4, 5, 6] as const) {
      expect(
        parseClientMessage({
          type: 'start_analysis',
          fen: 'startpos',
          multipv
        })
      ).toEqual({
        type: 'start_analysis',
        fen: 'startpos',
        multipv
      });
    }
  });

  test('accepts ponder lifecycle messages', () => {
    expect(
      parseClientMessage({
        type: 'start_ponder',
        fen: 'startpos',
        multipv: 2
      })
    ).toEqual({
      type: 'start_ponder',
      fen: 'startpos',
      multipv: 2
    });

    expect(
      parseClientMessage({
        type: 'ponderhit',
        fen: 'startpos'
      })
    ).toEqual({
      type: 'ponderhit',
      fen: 'startpos'
    });

    expect(parseClientMessage({ type: 'stop_ponder' })).toEqual({
      type: 'stop_ponder'
    });
  });

  test('rejects multipv outside 1..6', () => {
    for (const multipv of [0, 7]) {
      expect(() =>
        parseClientMessage({
          type: 'start_analysis',
          fen: 'startpos',
          multipv
        })
      ).toThrow(/^Invalid client message:/);
    }
  });

  test('rejects unknown message types', () => {
    expect(() =>
      parseClientMessage({
        type: 'ponder_unknown',
        fen: 'startpos'
      })
    ).toThrow(/^Invalid client message:/);
  });
});

describe('server protocol messages', () => {
  test('accepts analysis_state messages', () => {
    expect(
      serverMessageSchema.parse({
        type: 'analysis_state',
        active: true,
        fen: 'startpos',
        multipv: 2
      })
    ).toEqual({
      type: 'analysis_state',
      active: true,
      fen: 'startpos',
      multipv: 2
    });
  });

  test('accepts aggregator-shaped analysis_update messages', () => {
    const message = {
      type: 'analysis_update',
      fen: 'startpos',
      maxDepth: 12,
      elapsedMs: 1250,
      nodes: 300,
      nps: 400,
      lines: [
        {
          multipv: 1,
          depth: 12,
          scoreCp: 35,
          pv: ['h2e2', 'h9g7'],
          pvCn: ['h2e2', 'h9g7'],
          arrows: [{ from: 'h2', to: 'e2', rank: 1 }],
          raw: 'info depth 12 multipv 1 score cp 35 pv h2e2 h9g7'
        }
      ],
      debug: {
        lineCount: 1
      }
    };

    expect(serverMessageSchema.parse(message)).toEqual(message);
  });

  test('accepts analysis_error messages', () => {
    expect(
      serverMessageSchema.parse({
        type: 'analysis_error',
        code: 'ENGINE_EXITED',
        message: 'engine exited',
        retryable: true,
        details: { exitCode: 1 }
      })
    ).toEqual({
      type: 'analysis_error',
      code: 'ENGINE_EXITED',
      message: 'engine exited',
      retryable: true,
      details: { exitCode: 1 }
    });
  });

  test('accepts analysis_queued messages', () => {
    expect(
      serverMessageSchema.parse({
        type: 'analysis_queued',
        position: 2,
        maxQueue: 20
      })
    ).toEqual({
      type: 'analysis_queued',
      position: 2,
      maxQueue: 20
    });
  });
});

describe('environment config', () => {
  test('rejects missing or default access key in production', () => {
    expect(() => loadEnv({ NODE_ENV: 'production' })).toThrow();
    expect(() =>
      loadEnv({
        NODE_ENV: 'production',
        ACCESS_KEY: 'change-me',
        ADMIN_TOKEN: 'private-admin-key'
      })
    ).toThrow();
  });

  test('rejects missing or default admin token in production', () => {
    expect(() =>
      loadEnv({
        NODE_ENV: 'production',
        ACCESS_KEY: 'private-test-key'
      })
    ).toThrow();
    expect(() =>
      loadEnv({
        NODE_ENV: 'production',
        ACCESS_KEY: 'private-test-key',
        ADMIN_TOKEN: 'admin-change-me'
      })
    ).toThrow();
  });

  test('allows local default access key outside production', () => {
    expect(loadEnv({ NODE_ENV: 'development' }).ACCESS_KEY).toBe('change-me');
    expect(loadEnv({ NODE_ENV: 'test' }).ACCESS_KEY).toBe('change-me');
  });

  test('rejects ports outside 1..65535', () => {
    expect(() => loadEnv({ PORT: '0' })).toThrow();
    expect(() => loadEnv({ PORT: '65536' })).toThrow();
  });

  test('loads and validates runtime safety limits', () => {
    expect(
      loadEnv({
        MAX_WS_CONNECTIONS: '12',
        WS_RATE_LIMIT_MAX_MESSAGES: '30',
        WS_RATE_LIMIT_WINDOW_MS: '2000',
        MAX_ENGINE_PROCESSES: '3',
        MAX_ENGINE_QUEUE: '20',
        ENGINE_QUEUE_TIMEOUT_MS: '15000',
        SERVER_BASE_URL: 'http://127.0.0.1:8787',
        PROBE_TIMEOUT_MS: '5000',
        ALERT_STATE_FILE: 'logs/alert-state.json',
        ALERT_ACTIVE_CONNECTIONS_WARN: '30',
        ALERT_ENGINE_ACTIVE_WARN: '3',
        ALERT_ENGINE_QUEUE_WARN: '5',
        ALERT_ENGINE_REJECTED_WARN: '1'
      })
    ).toMatchObject({
      MAX_WS_CONNECTIONS: 12,
      WS_RATE_LIMIT_MAX_MESSAGES: 30,
      WS_RATE_LIMIT_WINDOW_MS: 2000,
      MAX_ENGINE_PROCESSES: 3,
      MAX_ENGINE_QUEUE: 20,
      ENGINE_QUEUE_TIMEOUT_MS: 15000,
      SERVER_BASE_URL: 'http://127.0.0.1:8787',
      PROBE_TIMEOUT_MS: 5000,
      ALERT_STATE_FILE: 'logs/alert-state.json',
      ALERT_ACTIVE_CONNECTIONS_WARN: 30,
      ALERT_ENGINE_ACTIVE_WARN: 3,
      ALERT_ENGINE_QUEUE_WARN: 5,
      ALERT_ENGINE_REJECTED_WARN: 1
    });

    expect(() => loadEnv({ MAX_WS_CONNECTIONS: '0' })).toThrow();
    expect(() => loadEnv({ WS_RATE_LIMIT_MAX_MESSAGES: '0' })).toThrow();
    expect(() => loadEnv({ WS_RATE_LIMIT_WINDOW_MS: '0' })).toThrow();
    expect(() => loadEnv({ MAX_ENGINE_PROCESSES: '0' })).toThrow();
    expect(() => loadEnv({ MAX_ENGINE_QUEUE: '-1' })).toThrow();
    expect(() => loadEnv({ ENGINE_QUEUE_TIMEOUT_MS: '0' })).toThrow();
    expect(() => loadEnv({ PROBE_TIMEOUT_MS: '0' })).toThrow();
    expect(() => loadEnv({ ALERT_ACTIVE_CONNECTIONS_WARN: '-1' })).toThrow();
    expect(() => loadEnv({ ALERT_ENGINE_ACTIVE_WARN: '-1' })).toThrow();
    expect(() => loadEnv({ ALERT_ENGINE_QUEUE_WARN: '-1' })).toThrow();
    expect(() => loadEnv({ ALERT_ENGINE_REJECTED_WARN: '-1' })).toThrow();
  });
});
