import type { IncomingMessage } from 'node:http';

export class AdminBodyError extends Error {
  constructor(
    readonly statusCode: number,
    readonly code: string,
    message: string
  ) {
    super(message);
  }
}

export async function readAdminJsonBody<T>(
  request: IncomingMessage,
  maxBytes = 7 * 1024 * 1024
): Promise<T> {
  const chunks: Buffer[] = [];
  let total = 0;

  for await (const chunk of request) {
    const buffer = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    total += buffer.length;

    if (total > maxBytes) {
      throw new AdminBodyError(413, 'ADMIN_FILE_TOO_LARGE', '请求内容超过大小限制');
    }

    chunks.push(buffer);
  }

  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8')) as T;
  } catch {
    throw new AdminBodyError(400, 'ADMIN_BAD_REQUEST', '请求 JSON 格式不正确');
  }
}
