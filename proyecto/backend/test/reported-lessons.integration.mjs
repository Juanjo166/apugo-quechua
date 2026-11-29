import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { Pool } from 'pg';
import { migrate } from '../dist/infrastructure/migrations.js';
import { LessonAttempts, ReportedResultGrader } from '../dist/modules/lesson-completion/application/lesson-attempts.js';
import { InvalidLessonAnswers } from '../dist/modules/lesson-completion/domain/lesson-scoring.js';
import { courseLessonResults } from '../dist/modules/lesson-completion/infrastructure/course-lesson-results.js';
import { PostgresLessonCompletionStore } from '../dist/modules/lesson-completion/infrastructure/postgres-lesson-completion.store.js';
import { GetCurrentAccount } from '../dist/modules/identity/application/accounts.js';
import { PostgresAccountRepository } from '../dist/modules/identity/infrastructure/postgres-account.repository.js';
import { GetLeaderboard } from '../dist/modules/leaderboard/application/leaderboard.js';
import { SaveRankingProfile } from '../dist/modules/leaderboard/application/ranking-profile.js';
import { PostgresLeaderboardRepository } from '../dist/modules/leaderboard/infrastructure/postgres-leaderboard.repository.js';
import { PostgresRankingProfileRepository } from '../dist/modules/leaderboard/infrastructure/postgres-ranking-profile.repository.js';

// SDD-009: registro informado de las lecciones publicadas, inscripcion
// automatica y ranking con alias, en un esquema PostgreSQL aislado.
test('lecciones publicadas con resultado informado, inscripcion y ranking', async t => {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString, options: `-c search_path=${schema}`, max: 8, connectionTimeoutMillis: 3000 });
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    await pool.query(`INSERT INTO app_users (id, firebase_uid, status) VALUES
      ($1,'reported-ana','active'), ($2,'reported-luis','active'), ($3,'reported-off','inactive')`,
    [randomUUID(), randomUUID(), randomUUID()]);
    const now = '2026-12-01T15:00:00.000Z';
    const clock = () => new Date(now);
    const attempts = new LessonAttempts(new PostgresLessonCompletionStore(pool, { enroll: true }),
      new ReportedResultGrader(courseLessonResults), clock);
    const profiles = new SaveRankingProfile(new PostgresRankingProfileRepository(pool));
    const leaderboard = new GetLeaderboard(new GetCurrentAccount(new PostgresAccountRepository(pool)),
      new PostgresLeaderboardRepository(pool), clock);
    const balance = async uid => (await pool.query(`SELECT a.total_xp::int AS xp, a.weekly_xp::int AS weekly,
      a.weekly_xp_week::text AS week, a.crowns, a.perfect_lessons AS perfect FROM lesson_completion_accounts a
      JOIN app_users u ON u.id = a.user_id WHERE u.firebase_uid = $1`, [uid])).rows[0];

    await t.test('la primera leccion inscribe la cuenta con saldo cero y no expone ejercicios', async () => {
      assert.equal(await balance('reported-ana'), undefined);
      const attempt = await attempts.start('reported-ana', 1);
      assert.equal(attempt.exerciseVersion, 'apugo-lessons-v1');
      assert.deepEqual(attempt.exercises, []);
      // La inscripcion usa la semana actual de Lima; el primer credito la ajusta.
      const { week, ...enrolled } = await balance('reported-ana');
      assert.deepEqual(enrolled, { xp: 0, weekly: 0, crowns: 0, perfect: 0 });
      assert.equal(new Date(`${week}T00:00:00Z`).getUTCDay(), 1);
      await assert.rejects(attempts.start('reported-off', 1), { code: 'account_inactive' });
      await assert.rejects(attempts.start('reported-nobody', 1), { code: 'profile_not_initialized' });
      await assert.rejects(attempts.start('reported-ana', 31), { code: 'lesson_not_found' });
    });

    await t.test('completa con 160 XP, es idempotente y rechaza otro resultado', async () => {
      const attempt = await attempts.start('reported-ana', 2);
      await assert.rejects(attempts.complete('reported-ana', attempt.attemptId, { correctFirstTry: 9 }), InvalidLessonAnswers);
      const receipt = await attempts.complete('reported-ana', attempt.attemptId, { correctFirstTry: 8 });
      assert.equal(receipt.score, 160);
      assert.equal(receipt.xpEarned, 160);
      assert.equal(receipt.isPerfect, true);
      assert.deepEqual(await attempts.complete('reported-ana', attempt.attemptId, { correctFirstTry: 8 }), receipt);
      await assert.rejects(attempts.complete('reported-ana', attempt.attemptId, { correctFirstTry: 7 }),
        { code: 'attempt_conflict' });
      await assert.rejects(attempts.complete('reported-luis', attempt.attemptId, { correctFirstTry: 8 }),
        { code: 'attempt_not_found' });
      assert.deepEqual(await balance('reported-ana'), { xp: 160, weekly: 160, week: '2026-11-30', crowns: 1, perfect: 1 });
    });

    await t.test('repetir una leccion da XP reducido sin otra corona', async () => {
      const attempt = await attempts.start('reported-ana', 2);
      const receipt = await attempts.complete('reported-ana', attempt.attemptId, { correctFirstTry: 5 });
      assert.equal(receipt.score, 130);
      assert.equal(receipt.firstCompletion, false);
      assert.equal(receipt.xpEarned, 43);
      assert.deepEqual(await balance('reported-ana'), { xp: 203, weekly: 203, week: '2026-11-30', crowns: 1, perfect: 1 });
    });

    await t.test('el alias inscribe, se normaliza y aparece en el ranking sin UID', async () => {
      const luis = await profiles.execute('reported-luis', '  Luis   Q. ');
      assert.equal(luis.displayName, 'Luis Q.');
      const again = await profiles.execute('reported-luis', 'Luis Quispe');
      assert.equal(again.rankingId, luis.rankingId);
      await profiles.execute('reported-ana', 'Ana');
      await assert.rejects(profiles.execute('reported-off', 'Off'), { code: 'account_inactive' });
      const all = await leaderboard.execute('reported-luis', 'all', 10);
      assert.deepEqual(all.entries.map(e => [e.displayName, e.xp, e.isMe]), [['Ana', '203', false], ['Luis Quispe', '0', true]]);
      const weekly = await leaderboard.execute('reported-ana', 'weekly', 10);
      assert.deepEqual(weekly.entries.map(e => [e.displayName, e.xp, e.isMe]), [['Ana', '203', true]]);
      assert.ok(!JSON.stringify(all).includes('reported-'));
    });
  } finally {
    await pool.end();
    await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`).catch(() => {});
    await admin.end();
  }
});
