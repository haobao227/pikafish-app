import { describe, expect, test } from 'vitest';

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

  test('accepts start_analysis with multipv 1 to 3', () => {
    for (const multipv of [1, 2, 3] as const) {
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

  test('rejects multipv outside 1..3', () => {
    for (const multipv of [0, 4]) {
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
        type: 'ponder',
        fen: 'startpos'
      })
    ).toThrow(/^Invalid client message:/);
  });
});
