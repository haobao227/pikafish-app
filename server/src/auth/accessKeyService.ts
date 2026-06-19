import type { AccessKeyPublicDto } from './accessKeyTypes.js';
import { fullLegacyEntitlements } from './accessKeyTypes.js';
import { hashAccessKeySecret } from './accessKeySecrets.js';
import { toAccessKeyPublicDto, type AccessKeyRepository } from './accessKeyRepository.js';

export interface UserKeyIdentity {
  kind: 'user_key';
  keyId: string;
  label: string;
  entitlements: string[];
  expiresAt: string | null;
}
export interface LegacyAccessKeyIdentity {
  kind: 'legacy_access_key';
  keyId: 'legacy';
  label: 'ACCESS_KEY';
  entitlements: string[];
  expiresAt: null;
}

export type AccessIdentity = UserKeyIdentity | LegacyAccessKeyIdentity;

export type AccessKeyValidationResult =
  | { ok: true; identity: UserKeyIdentity; key: AccessKeyPublicDto }
  | {
      ok: false;
      code: 'KEY_MISSING' | 'KEY_INVALID' | 'KEY_DISABLED' | 'KEY_EXPIRED';
      message: string;
    };

export class AccessKeyService {
  constructor(
    private readonly options: {
      repository: AccessKeyRepository;
      now?: () => Date;
    }
  ) {}

  async validateSecret(secret: string): Promise<AccessKeyValidationResult> {
    const trimmed = secret.trim();
    if (trimmed.length === 0) {
      return { ok: false, code: 'KEY_MISSING', message: '用户 Key 不能为空' };
    }

    const file = await this.options.repository.load();
    const hash = hashAccessKeySecret(trimmed);
    const record = file.keys.find((item) => item.secretHash === hash);
    if (record === undefined) {
      return { ok: false, code: 'KEY_INVALID', message: '用户 Key 无效' };
    }

    if (record.status !== 'active') {
      return { ok: false, code: 'KEY_DISABLED', message: '用户 Key 已禁用' };
    }

    if (record.expiresAt !== null && new Date(record.expiresAt).getTime() <= this.now().getTime()) {
      return { ok: false, code: 'KEY_EXPIRED', message: '用户 Key 已过期' };
    }

    record.lastUsedAt = this.now().toISOString();
    await this.options.repository.save(file);

    return {
      ok: true,
      key: toAccessKeyPublicDto(record),
      identity: {
        kind: 'user_key',
        keyId: record.id,
        label: record.label,
        entitlements: record.entitlements,
        expiresAt: record.expiresAt
      }
    };
  }

  hasEntitlement(identity: AccessIdentity, entitlement: string | null): boolean {
    if (identity.kind === 'legacy_access_key') {
      return true;
    }

    if (entitlement === null || entitlement.trim().length === 0) {
      return true;
    }

    return identity.entitlements.includes('records_all') || identity.entitlements.includes(entitlement);
  }

  legacyIdentity(): LegacyAccessKeyIdentity {
    return {
      kind: 'legacy_access_key',
      keyId: 'legacy',
      label: 'ACCESS_KEY',
      entitlements: [...fullLegacyEntitlements],
      expiresAt: null
    };
  }

  private now(): Date {
    return this.options.now?.() ?? new Date();
  }
}
