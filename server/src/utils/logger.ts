export interface Logger {
  info(message: string, meta?: Record<string, unknown>): void;
  warn(message: string, meta?: Record<string, unknown>): void;
  error(message: string, meta?: Record<string, unknown>): void;
}

const REDACTED = '[REDACTED]';
const UNAVAILABLE = '[metadata unavailable]';
const SENSITIVE_KEYS = new Set(['accesskey', 'access_key', 'authorization', 'token', 'password', 'secret']);

function redactMetadata(value: unknown, seen = new WeakSet<object>()): unknown {
  if (Array.isArray(value)) {
    return value.map((item) => redactMetadata(item, seen));
  }

  if (value === null || typeof value !== 'object') {
    return value;
  }

  if (seen.has(value)) {
    return '[Circular]';
  }

  seen.add(value);

  const redactedEntries = Object.fromEntries(
    Object.entries(value).map(([key, entry]) => [
      key,
      SENSITIVE_KEYS.has(key.toLowerCase()) ? REDACTED : redactMetadata(entry, seen)
    ])
  );

  if (value instanceof Error) {
    return {
      name: value.name,
      message: value.message,
      ...redactedEntries
    };
  }

  return redactedEntries;
}

function serializeMeta(meta?: Record<string, unknown>) {
  if (!meta) {
    return '';
  }

  try {
    return JSON.stringify(redactMetadata(meta));
  } catch {
    return UNAVAILABLE;
  }
}

function write(level: 'info' | 'warn' | 'error', message: string, meta?: Record<string, unknown>) {
  const safeMeta = serializeMeta(meta);
  const line = `[${new Date().toISOString()}] ${level.toUpperCase()} ${message} ${safeMeta}`.trim();
  if (level === 'error') console.error(line);
  else console.log(line);
}

export const logger: Logger = {
  info: (message, meta) => write('info', message, meta),
  warn: (message, meta) => write('warn', message, meta),
  error: (message, meta) => write('error', message, meta)
};
