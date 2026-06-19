import { randomBytes } from 'node:crypto';

import {
  defaultEntitlements,
  toAccessKeyPublicDto,
  type AccessKeyRepository
} from '../../auth/accessKeyRepository.js';
import { generateAccessKeySecret, hashAccessKeySecret } from '../../auth/accessKeySecrets.js';
import type { AccessKeyPublicDto, AccessKeyStatus } from '../../auth/accessKeyTypes.js';

export interface CreateAccessKeyInput {
  label: string;
  entitlements: string[];
  expiresAt: string | null;
  note: string;
}

export interface UpdateAccessKeyInput {
  label?: string;
  status?: AccessKeyStatus;
  entitlements?: string[];
  expiresAt?: string | null;
  note?: string;
}

export interface CreatedAccessKeyDto {
  key: AccessKeyPublicDto;
  secret: string;
}

export class AccessKeyAdminService {
  constructor(
    private readonly options: {
      repository: AccessKeyRepository;
      now?: () => Date;
    }
  ) {}

  async listKeys(): Promise<AccessKeyPublicDto[]> {
    const file = await this.options.repository.load();
    return file.keys.map(toAccessKeyPublicDto).sort((left, right) => {
      return right.createdAt.localeCompare(left.createdAt);
    });
  }

  listEntitlements() {
    return defaultEntitlements;
  }

  async createKey(input: CreateAccessKeyInput): Promise<CreatedAccessKeyDto> {
    const file = await this.options.repository.load();
    const now = this.now().toISOString();
    const secret = generateAccessKeySecret();
    const record = {
      id: this.createId(),
      label: input.label.trim(),
      secretHash: hashAccessKeySecret(secret),
      status: 'active' as const,
      entitlements: normalizeEntitlements(input.entitlements),
      expiresAt: normalizeNullableText(input.expiresAt),
      createdAt: now,
      updatedAt: now,
      lastUsedAt: null,
      note: input.note.trim()
    };

    file.keys.push(record);
    await this.options.repository.save(file);
    return { key: toAccessKeyPublicDto(record), secret };
  }

  async updateKey(keyId: string, input: UpdateAccessKeyInput): Promise<AccessKeyPublicDto> {
    const file = await this.options.repository.load();
    const record = file.keys.find((item) => item.id === keyId);
    if (!record) {
      throw new Error('用户 Key 不存在');
    }

    if (input.label !== undefined) {
      record.label = input.label.trim();
    }
    if (input.status !== undefined) {
      record.status = input.status;
    }
    if (input.entitlements !== undefined) {
      record.entitlements = normalizeEntitlements(input.entitlements);
    }
    if (input.expiresAt !== undefined) {
      record.expiresAt = normalizeNullableText(input.expiresAt);
    }
    if (input.note !== undefined) {
      record.note = input.note.trim();
    }
    record.updatedAt = this.now().toISOString();

    await this.options.repository.save(file);
    return toAccessKeyPublicDto(record);
  }

  async deleteKey(keyId: string): Promise<void> {
    const file = await this.options.repository.load();
    const nextKeys = file.keys.filter((item) => item.id !== keyId);
    if (nextKeys.length === file.keys.length) {
      throw new Error('用户 Key 不存在');
    }

    await this.options.repository.save({ version: file.version, keys: nextKeys });
  }

  private createId(): string {
    return `key_${this.now().getTime()}_${randomBytes(3).toString('hex')}`;
  }

  private now(): Date {
    return this.options.now?.() ?? new Date();
  }
}

function normalizeEntitlements(values: string[]): string[] {
  return [...new Set(values.map((value) => value.trim()).filter(Boolean))];
}

function normalizeNullableText(value: string | null): string | null {
  const normalized = value?.trim() ?? '';
  return normalized.length === 0 ? null : normalized;
}
