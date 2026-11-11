import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Pool } from 'pg';

// Ejecutar explicitamente contra la base local de Compose; nunca usar produccion.
test('integracion: SQL real, rollback y conexiones liberadas', async () => {
  assert.ok(process.env.TEST_DATABASE_URL, 'Configura TEST_DATABASE_URL para esta prueba.');
  const pool = new Pool({ connectionString: process.env.TEST_DATABASE_URL, max: 2, connectionTimeoutMillis: 3000 });
  try {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      await client.query('CREATE TEMP TABLE apugo_probe (value integer) ON COMMIT DROP');
      await client.query('INSERT INTO apugo_probe VALUES ($1)', [42]);
      assert.equal((await client.query('SELECT value FROM apugo_probe')).rows[0].value, 42);
      await client.query('ROLLBACK');
    } finally {
      client.release();
    }
    const results = await Promise.all(Array.from({ length: 8 }, () => pool.query('SELECT 1 AS value')));
    assert.ok(results.every(result => result.rows[0].value === 1));
  } finally {
    await pool.end();
  }
});
