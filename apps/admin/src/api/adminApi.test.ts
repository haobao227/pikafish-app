import { afterEach, describe, expect, test, vi } from 'vitest';

import { AdminApi, bytesToBase64 } from './adminApi';

afterEach(() => {
  vi.restoreAllMocks();
});

describe('bytesToBase64', () => {
  test('encodes uploaded CBF bytes without losing binary data', () => {
    const bytes = new Uint8Array([0x3c, 0x43, 0x42, 0x46, 0x2f, 0x3e, 0x00, 0xff]);

    expect(bytesToBase64(bytes)).toBe('PENC Ri8+AP8='.replace(' ', ''));
  });
});

describe('AdminApi record mutations', () => {
  test('updateSource sends PATCH request to encoded source path with JSON body', async () => {
    const fetchMock = mockAdminFetch({
      source: {
        fileName: 'demo source.cbf',
        title: 'Renamed',
        sizeBytes: 12,
        sortOrder: 30,
        published: false
      }
    });
    const api = new AdminApi(() => 'secret');

    const result = await api.updateSource('cat/one', 'demo source.cbf', {
      title: 'Renamed',
      sortOrder: 30,
      published: false
    });

    expect(fetchMock).toHaveBeenCalledWith(
      '/api/admin/records/categories/cat%2Fone/sources/demo%20source.cbf',
      expect.objectContaining({
        method: 'PATCH',
        body: JSON.stringify({
          title: 'Renamed',
          sortOrder: 30,
          published: false
        })
      })
    );
    expect(result.title).toBe('Renamed');
  });

  test('updateCategory sends PATCH request to encoded category path', async () => {
    const fetchMock = mockAdminFetch({
      category: {
        id: 'cat one',
        title: 'Category',
        sourceDir: 'Category',
        sortOrder: 20,
        accessTier: 'free',
        entitlementKey: null,
        locked: false,
        published: true
      }
    });
    const api = new AdminApi(() => 'secret');

    await api.updateCategory('cat one', { title: 'Category', published: true });

    expect(fetchMock).toHaveBeenCalledWith(
      '/api/admin/records/categories/cat%20one',
      expect.objectContaining({
        method: 'PATCH',
        body: JSON.stringify({ title: 'Category', published: true })
      })
    );
  });

  test('deleteSource sends DELETE request to encoded source path', async () => {
    const fetchMock = mockAdminFetch({});
    const api = new AdminApi(() => 'secret');

    await api.deleteSource('cat one', 'source/one.cbf');

    expect(fetchMock).toHaveBeenCalledWith(
      '/api/admin/records/categories/cat%20one/sources/source%2Fone.cbf',
      expect.objectContaining({ method: 'DELETE' })
    );
  });

  test('deleteCategory sends DELETE request to encoded category path', async () => {
    const fetchMock = mockAdminFetch({});
    const api = new AdminApi(() => 'secret');

    await api.deleteCategory('cat one');

    expect(fetchMock).toHaveBeenCalledWith(
      '/api/admin/records/categories/cat%20one',
      expect.objectContaining({ method: 'DELETE' })
    );
  });
});

function mockAdminFetch(body: Record<string, unknown>) {
  const fetchMock = vi.fn(async () => new Response(JSON.stringify({ ok: true, ...body })));
  vi.stubGlobal('fetch', fetchMock);
  return fetchMock;
}
