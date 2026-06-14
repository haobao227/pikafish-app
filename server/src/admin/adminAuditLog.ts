import { appendFile, mkdir } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';

export interface AdminAuditEvent {
  time: string;
  action: string;
  target: string;
  ok: boolean;
  message?: string;
}

export class AdminAuditLog {
  constructor(private readonly adminDataRoot: string) {}

  async write(event: AdminAuditEvent): Promise<void> {
    const logPath = resolve(this.adminDataRoot, 'audit-log.jsonl');
    await mkdir(dirname(logPath), { recursive: true });
    await appendFile(logPath, `${JSON.stringify(event)}\n`, 'utf8');
  }
}
