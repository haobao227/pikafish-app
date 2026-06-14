import { describe, expect, test } from 'vitest';

import { bytesToBase64 } from './adminApi';

describe('bytesToBase64', () => {
  test('encodes uploaded CBF bytes without losing binary data', () => {
    const bytes = new Uint8Array([0x3c, 0x43, 0x42, 0x46, 0x2f, 0x3e, 0x00, 0xff]);

    expect(bytesToBase64(bytes)).toBe('PENC Ri8+AP8='.replace(' ', ''));
  });
});
