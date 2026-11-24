import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Account } from '../src/modules/identity/domain/account.js';
import { AccountRepository } from '../src/modules/identity/application/ports/account.repository.js';
import {
  BootstrapAccount, GetCurrentAccount, AccountInactiveError, ProfileNotInitializedError,
} from '../src/modules/identity/application/accounts.js';

const account: Account = {
  id: 'internal-id', role: 'teacher', status: 'active', createdAt: new Date(),
};

function repository(value: Account | null): AccountRepository {
  return {
    findByFirebaseUid: async () => value,
    provision: async () => { assert.ok(value); return value; },
  };
}

test('casos de uso preservan rol y no exponen UID', async () => {
  const bootstrap = new BootstrapAccount(repository(account));
  const current = new GetCurrentAccount(repository(account));
  assert.equal(await bootstrap.execute('verified-user'), account);
  assert.equal(await current.execute('verified-user'), account);
  assert.equal('firebaseUid' in account, false);
});

test('ambos casos de uso rechazan cuentas inactivas sin reactivarlas', async () => {
  const inactive = { ...account, status: 'inactive' as const };
  await assert.rejects(new BootstrapAccount(repository(inactive)).execute('verified-user'), AccountInactiveError);
  await assert.rejects(new GetCurrentAccount(repository(inactive)).execute('verified-user'), AccountInactiveError);
});

test('consultar no crea perfiles ausentes', async () => {
  await assert.rejects(new GetCurrentAccount(repository(null)).execute('unknown'), ProfileNotInitializedError);
});

test('UID invalido se rechaza antes de acceder al repositorio', async () => {
  const notCalled: AccountRepository = {
    provision: async () => { throw new Error('No se debe invocar'); },
    findByFirebaseUid: async () => { throw new Error('No se debe invocar'); },
  };
  for (const uid of ['', 'a'.repeat(129)]) {
    await assert.rejects(new BootstrapAccount(notCalled).execute(uid), /Identidad verificada invalida/);
    await assert.rejects(new GetCurrentAccount(notCalled).execute(uid), /Identidad verificada invalida/);
  }
});
