import { Account } from '../domain/account.js';
import { AccountRepository } from './ports/account.repository.js';

export class AccountInactiveError extends Error {
  constructor() { super('Cuenta inactiva.'); }
}

export class ProfileNotInitializedError extends Error {
  constructor() { super('Perfil no inicializado.'); }
}

function validateUid(uid: string): void {
  if (typeof uid !== 'string' || uid.length === 0 || uid.length > 128) {
    throw new Error('Identidad verificada invalida.');
  }
}

function active(account: Account): Account {
  if (account.status !== 'active') throw new AccountInactiveError();
  return account;
}

// Los UID de entrada deben proceder del verificador, nunca del body HTTP.
export class BootstrapAccount {
  constructor(private readonly accounts: AccountRepository) {}

  async execute(verifiedUid: string): Promise<Account> {
    validateUid(verifiedUid);
    return active(await this.accounts.provision(verifiedUid));
  }
}

export class GetCurrentAccount {
  constructor(private readonly accounts: AccountRepository) {}

  async execute(verifiedUid: string): Promise<Account> {
    validateUid(verifiedUid);
    const account = await this.accounts.findByFirebaseUid(verifiedUid);
    if (!account) throw new ProfileNotInitializedError();
    return active(account);
  }
}
