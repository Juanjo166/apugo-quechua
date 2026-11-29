import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { Pool } from 'pg';
import { migrate } from '../dist/infrastructure/migrations.js';
import { PostgresAccountRepository } from '../dist/modules/identity/infrastructure/postgres-account.repository.js';
import { BootstrapAccount, AccountInactiveError } from '../dist/modules/identity/application/accounts.js';

test('usuarios y migraciones contra PostgreSQL real en esquema aislado', async (t) => {
  assert.ok(process.env.TEST_DATABASE_URL, 'Configura TEST_DATABASE_URL local.');
  const admin = new Pool({ connectionString: process.env.TEST_DATABASE_URL, max: 1 });
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  let pool;
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    pool = new Pool({
      connectionString: process.env.TEST_DATABASE_URL,
      options: `-c search_path=${schema}`,
      max: 10,
      connectionTimeoutMillis: 3000,
    });
    const repository = new PostgresAccountRepository(pool);
    await t.test('migracion desde cero y ejecuciones concurrentes idempotentes', async () => {
      const results = await Promise.all([migrate(pool), migrate(pool)]);
      const applied = ['001_create_app_users.sql', '002_create_course_lessons.sql', '003_create_lesson_progress.sql',
        '004_create_lesson_completion_trial.sql', '005_create_activity_rewards.sql', '006_index_trial_leaderboard.sql',
        '007_create_teaching_pilot_administration.sql', '008_create_teaching_pilot_content.sql',
        '009_create_teaching_pilot_evaluations.sql', '010_enable_row_level_security.sql', '011_teaching_classes.sql'];
      assert.deepEqual(results.flat().sort(), applied);
      assert.deepEqual(await migrate(pool), []);
      assert.deepEqual((await pool.query('SELECT name FROM schema_migrations ORDER BY name')).rows.map(row => row.name), applied);
    });
    await t.test('50 bootstrap concurrentes crean exactamente una cuenta', async () => {
      const results = await Promise.all(Array.from({ length: 50 }, () => repository.provision('synthetic-user')));
      assert.equal(new Set(results.map(account => account.id)).size, 1);
      assert.ok(results.every(account => account.role === 'student' && account.status === 'active'));
      assert.equal((await pool.query('SELECT count(*)::int AS count FROM app_users')).rows[0].count, 1);
      assert.deepEqual(await repository.findByFirebaseUid('synthetic-user'), results[0]);
      assert.equal(await repository.findByFirebaseUid('unknown'), null);
    });
    await t.test('reintentos preservan roles, ID, fecha y estado inactivo', async () => {
      const first = await repository.provision('synthetic-teacher');
      for (const role of ['teacher', 'admin']) {
        await pool.query('UPDATE app_users SET role=$1 WHERE firebase_uid=$2', [role, 'synthetic-teacher']);
        const repeated = await repository.provision('synthetic-teacher');
        assert.equal(repeated.id, first.id);
        assert.equal(repeated.role, role);
        assert.deepEqual(repeated.createdAt, first.createdAt);
      }
      await pool.query('UPDATE app_users SET status=$1 WHERE firebase_uid=$2', ['inactive', 'synthetic-teacher']);
      await assert.rejects(new BootstrapAccount(repository).execute('synthetic-teacher'), AccountInactiveError);
      assert.equal((await repository.findByFirebaseUid('synthetic-teacher')).status, 'inactive');
    });
    await t.test('restricciones rechazan UID duplicado, rol y estado invalidos', async () => {
      await assert.rejects(pool.query('INSERT INTO app_users (id, firebase_uid) VALUES ($1,$2)', [randomUUID(), 'synthetic-user']), { code: '23505' });
      await assert.rejects(pool.query('UPDATE app_users SET role=$1', ['superuser']), { code: '23514' });
      await assert.rejects(pool.query('UPDATE app_users SET status=$1', ['enabled']), { code: '23514' });
      await assert.rejects(pool.query('INSERT INTO app_users (id, firebase_uid) VALUES ($1,$2)', [randomUUID(), '']), { code: '23514' });
    });
    await t.test('SQL parametrizado trata el UID como dato y conserva la tabla', async () => {
      const uid = "synthetic'; DROP TABLE app_users; --";
      const account = await repository.provision(uid);
      assert.equal((await repository.findByFirebaseUid(uid)).id, account.id);
      assert.equal((await pool.query('SELECT count(*)::int AS count FROM app_users')).rows[0].count, 3);
    });
    await t.test('historial alterado aborta migracion sin aplicar cambios', async () => {
      const name = '001_create_app_users.sql';
      const original = (await pool.query('SELECT checksum FROM schema_migrations WHERE name=$1', [name])).rows[0].checksum;
      await pool.query('UPDATE schema_migrations SET checksum=$1 WHERE name=$2', ['altered', name]);
      await assert.rejects(migrate(pool), /modificada/);
      await pool.query('UPDATE schema_migrations SET checksum=$1 WHERE name=$2', [original, name]);
      assert.deepEqual(await migrate(pool), []);
    });
  } finally {
    await pool?.end();
    // El nombre se genera internamente; borrar solo el esquema de esta prueba.
    await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    await admin.end();
  }
});
