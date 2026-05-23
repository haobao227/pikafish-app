export interface Logger {
  info(message: string, meta?: Record<string, unknown>): void;
  warn(message: string, meta?: Record<string, unknown>): void;
  error(message: string, meta?: Record<string, unknown>): void;
}

function write(level: 'info' | 'warn' | 'error', message: string, meta?: Record<string, unknown>) {
  const safeMeta = meta ? JSON.stringify(meta) : '';
  const line = `[${new Date().toISOString()}] ${level.toUpperCase()} ${message} ${safeMeta}`.trim();
  if (level === 'error') console.error(line);
  else console.log(line);
}

export const logger: Logger = {
  info: (message, meta) => write('info', message, meta),
  warn: (message, meta) => write('warn', message, meta),
  error: (message, meta) => write('error', message, meta)
};
