import { Account } from '../../domain/account.js';

export const ACCOUNT_REPOSITORY = Symbol('ACCOUNT_REPOSITORY');

export interface AccountRepository {
  findByFirebaseUid(uid: string): Promise<Account | null>;
  provision(uid: string): Promise<Account>;
}
