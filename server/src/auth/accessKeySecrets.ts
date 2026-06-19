import { createHash, randomBytes } from 'node:crypto';

export function generateAccessKeySecret(): string {
  const left = randomBytes(4).toString('hex').toUpperCase();
  const midLeft = randomBytes(3).toString('hex').toUpperCase();
  const midRight = randomBytes(3).toString('hex').toUpperCase();
  const right = randomBytes(4).toString('hex').toUpperCase();
  return `pk_live_${left}-${midLeft}-${midRight}-${right}`;
}
export function hashAccessKeySecret(secret: string): string {
  return createHash('sha256').update(secret.trim(), 'utf8').digest('hex');
}
