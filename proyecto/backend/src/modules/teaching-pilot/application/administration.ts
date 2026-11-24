import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto';
import { Role, AccountStatus } from '../../identity/domain/account.js';

export const teachingWriteLock = 700007;
export const pageSize = 25;
export type PilotErrorCode = 'bad_request' | 'forbidden' | 'not_found' | 'conflict' | 'database_unavailable';
export class PilotError extends Error {
  constructor(readonly code: PilotErrorCode) { super(code); }
}

export interface AccountInput {
  version: number;
  role: Role;
  status: AccountStatus;
}

export interface GroupInput {
  version: number;
  name: string;
  teacherId: string;
  studentIds: string[];
  active: boolean;
}

export interface PageKey { id: string; at?: string; position?: number }

export const isUuid = (value: unknown): value is string =>
  typeof value === 'string' && /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(value);

export class PilotCursor {
  private readonly secret = randomBytes(32);

  private signature(value: string, scope: string): Buffer {
    return createHmac('sha256', this.secret).update(scope).update('\0').update(value).digest();
  }

  encode(key: PageKey, scope: string): string {
    const payload = Buffer.from(JSON.stringify(key)).toString('base64url');
    return payload + '.' + this.signature(payload, scope).toString('base64url');
  }

  decode(cursor: string | undefined, scope: string, audit: boolean): PageKey | undefined {
    if (cursor === undefined) return;
    const match = /^([A-Za-z0-9_-]+)\.([A-Za-z0-9_-]{43})$/.exec(cursor);
    if (!match || cursor.length > 512) throw new PilotError('bad_request');
    const mac = Buffer.from(match[2], 'base64url');
    if (mac.length !== 32 || !timingSafeEqual(mac, this.signature(match[1], scope))) {
      throw new PilotError('bad_request');
    }
    const key = JSON.parse(Buffer.from(match[1], 'base64url').toString()) as PageKey;
    if (!isUuid(key.id) || (audit && (typeof key.at !== 'string' || !Number.isFinite(Date.parse(key.at))))) {
      throw new PilotError('bad_request');
    }
    return key;
  }
}
