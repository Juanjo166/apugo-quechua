import assert from 'node:assert/strict';
import { test } from 'node:test';
import { PostgresAccountRepository } from '../src/modules/identity/infrastructure/postgres-account.repository.js';
import { AccountStorageUnavailable } from '../src/modules/identity/application/ports/account-storage-error.js';

test('repositorio distingue indisponibilidad SQL de errores internos', async () => {
  for (const error of [
    { code: 'ECONNREFUSED' }, { code: '08006' }, { code: '57P01' },
    { code: '53300' }, { code: '57014' }, new Error('Query read timeout'),
    new Error('timeout exceeded when trying to connect'),
  ]) {
    const repo = new PostgresAccountRepository({ query: async () => { throw error; } });
    await assert.rejects(repo.findByFirebaseUid('verified-user'), AccountStorageUnavailable);
    await assert.rejects(repo.provision('verified-user'), AccountStorageUnavailable);
  }
  const bug = Object.assign(new Error('private SQL detail'), { code: '42601' });
  const repo = new PostgresAccountRepository({ query: async () => { throw bug; } });
  await assert.rejects(repo.provision('verified-user'), error => error === bug);
});
