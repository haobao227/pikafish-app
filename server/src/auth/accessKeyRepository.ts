import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';

import { z } from 'zod';

import type { AccessKeyFile, AccessKeyPublicDto, EntitlementDefinition } from './accessKeyTypes.js';

const accessKeyFileSchema = z.object({
  version: z.literal(1),
  keys: z.array(
    z.object({
      id: z.string().min(1),
      label: z.string().min(1),
      secretHash: z.string().regex(/^[a-f0-9]{64}$/),
      status: z.enum(['active', 'disabled']),
      entitlements: z.array(z.string().min(1)),
      expiresAt: z.string().min(1).nullable(),
      createdAt: z.string().min(1),
      updatedAt: z.string().min(1),
      lastUsedAt: z.string().min(1).nullable(),
      note: z.string()
    })
  )
});

export const defaultEntitlements: EntitlementDefinition[] = [
  {
    key: 'online_engine',
    title: '线上引擎分析',
    description: '允许连接服务器 Pikafish 引擎分析'
  },
  {
    key: 'local_engine',
    title: '本地引擎权限（预留）',
    description: 'NNUE 权重下载已公开；该权限暂不控制第一版功能'
  },
  {
    key: 'records_free',
    title: '免费线上棋谱',
    description: '允许访问免费线上棋谱'
  },
  {
    key: 'records_all',
    title: '全部线上棋谱',
    description: '允许访问全部线上棋谱'
  }
];

export class AccessKeyRepository {
  constructor(private readonly root: string) {}

  async load(): Promise<AccessKeyFile> {
    try {
      const raw = await readFile(this.filePath, 'utf8');
      return accessKeyFileSchema.parse(JSON.parse(raw));
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code === 'ENOENT') {
        return { version: 1, keys: [] };
      }
      throw error;
    }
  }

  async save(file: AccessKeyFile): Promise<void> {
    const parsed = accessKeyFileSchema.parse(file);
    await mkdir(dirname(this.filePath), { recursive: true });
    await writeFile(this.filePath, `${JSON.stringify(parsed, null, 2)}\n`, 'utf8');
  }

  private get filePath(): string {
    return join(this.root, 'access-keys.json');
  }
}
export function toAccessKeyPublicDto(record: AccessKeyFile['keys'][number]): AccessKeyPublicDto {
  return {
    id: record.id,
    label: record.label,
    status: record.status,
    entitlements: record.entitlements,
    expiresAt: record.expiresAt,
    createdAt: record.createdAt,
    updatedAt: record.updatedAt,
    lastUsedAt: record.lastUsedAt,
    note: record.note
  };
}
