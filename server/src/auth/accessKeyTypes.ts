export type AccessKeyStatus = 'active' | 'disabled';

export interface AccessKeyRecord {
  id: string;
  label: string;
  secretHash: string;
  status: AccessKeyStatus;
  entitlements: string[];
  expiresAt: string | null;
  createdAt: string;
  updatedAt: string;
  lastUsedAt: string | null;
  note: string;
}

export interface AccessKeyFile {
  version: 1;
  keys: AccessKeyRecord[];
}

export interface EntitlementDefinition {
  key: string;
  title: string;
  description: string;
}

export interface AccessKeyPublicDto {
  id: string;
  label: string;
  status: AccessKeyStatus;
  entitlements: string[];
  expiresAt: string | null;
  createdAt: string;
  updatedAt: string;
  lastUsedAt: string | null;
  note: string;
}

export const fullLegacyEntitlements = [
  'online_engine',
  'local_engine',
  'records_free',
  'records_all'
] as const;
