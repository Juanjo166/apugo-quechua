import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { Pool } from 'pg';
import { migrate } from '../dist/infrastructure/migrations.js';
import { LessonAttempts } from '../dist/modules/lesson-completion/application/lesson-attempts.js';
import { InvalidLessonAnswers } from '../dist/modules/lesson-completion/domain/lesson-scoring.js';
import { PostgresLessonCompletionStore } from '../dist/modules/lesson-completion/infrastructure/postgres-lesson-completion.store.js';
import { syntheticLessonCatalog } from '../dist/modules/lesson-completion/infrastructure/synthetic-lesson-exercises.js';

const uid = 'synthetic-lesson-attempts';
const otherUid = 'synthetic-lesson-other';
const answer = (exerciseId, optionId) => ({ exerciseId, optionId });
const perfect = [answer('item-1', 'a'), answer('item-2', 'b'), answer('item-3', 'c')];
const retry = [answer('item-1', 'b'), ...perfect.slice(1), perfect[0]];

test('intentos, recibos y recompensas transaccionales en PostgreSQL aislado', async t => {
  const connectionString = process.env.TEST_DATABASE_URL;
  assert.ok(connectionString, 'Configura TEST_DATABASE_URL local.');
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString, options: `-c search_path=${schema}`, max: 8, connectionTimeoutMillis: 3000 });
  try {
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    const owner = randomUUID();
    const other = randomUUID();
    await pool.query(`INSERT INTO app_users (id, firebase_uid, status)
      VALUES ($1,$2,'active'), ($3,$4,'active'), ($5,'synthetic-disabled','active'), ($6,'synthetic-inactive','inactive')`,
    [owner, uid, other, otherUid, randomUUID(), randomUUID()]);
    await pool.query(`INSERT INTO lesson_completion_accounts
      (user_id, source_updated_at, total_xp, weekly_xp, weekly_xp_week, crowns, streak, perfect_lessons)
      VALUES ($1,'2026-11-08T12:00:00Z',0,0,'2026-11-02',0,0,0), ($2,'2026-11-08T12:00:00Z',0,0,'2026-11-02',0,0,0)`,
    [owner, other]);
    let now = '2026-11-09T04:50:00.000Z';
    const attempts = new LessonAttempts(new PostgresLessonCompletionStore(pool), syntheticLessonCatalog, () => new Date(now));
    const state = async (userId = owner) => (await pool.query(`SELECT a.total_xp, a.weekly_xp, a.weekly_xp_week::text,
      a.crowns, a.streak, a.perfect_lessons, a.last_activity_at,
      (SELECT jsonb_agg(p ORDER BY lesson_id) FROM lesson_completion_progress p WHERE p.user_id = a.user_id) AS progress,
      (SELECT count(*)::int FROM lesson_completion_receipts r JOIN lesson_completion_attempts i
        ON i.id = r.attempt_id WHERE i.user_id = a.user_id) AS receipts
      FROM lesson_completion_accounts a WHERE a.user_id = $1`, [userId])).rows[0];
    const untouched = await state(other);
    const initial = await state();
    const first = await attempts.start(uid, 1);

    await t.test('inicio fija version y vencimiento sin exponer la clave; valida cuenta y propiedad', async () => {
      assert.equal(first.exerciseVersion, 'synthetic-lesson-1-v1');
      assert.equal(first.expiresAt, '2026-11-09T05:20:00.000Z');
      assert.equal(first.exercises.length, 3);
      for (const exercise of first.exercises) assert.deepEqual(Object.keys(exercise).sort(), ['id', 'options', 'prompt']);
      await assert.rejects(attempts.start('synthetic-disabled', 1), { code: 'trial_disabled' });
      await assert.rejects(attempts.start('synthetic-inactive', 1), { code: 'account_inactive' });
      await assert.rejects(attempts.start('synthetic-missing', 1), { code: 'profile_not_initialized' });
      await assert.rejects(attempts.start(uid, 2), { code: 'lesson_not_found' });
      await assert.rejects(attempts.complete(otherUid, first.attemptId, perfect), { code: 'attempt_not_found' });
      await assert.rejects(attempts.complete(otherUid, randomUUID(), perfect), { code: 'attempt_not_found' });
      await assert.rejects(attempts.complete(uid, first.attemptId, perfect.slice(0, 2)), InvalidLessonAnswers);
      assert.deepEqual(await state(), initial);
    });

    let firstReceipt;
    await t.test('reenvios simultaneos confirman una sola vez y devuelven el mismo recibo', async () => {
      now = '2026-11-09T04:59:59.999Z';
      const receipts = await Promise.all(Array.from({ length: 10 }, () => attempts.complete(uid, first.attemptId, perfect)));
      firstReceipt = receipts[0];
      assert.ok(receipts.every(receipt => receipt.xpEarned === 60 && receipt.firstCompletion));
      for (const receipt of receipts) assert.deepEqual(receipt, firstReceipt);
      assert.equal(firstReceipt.confirmedAt, now);
      assert.equal(firstReceipt.progress.timesCompleted, 1);
      assert.ok(!Object.hasOwn(firstReceipt, 'answersHash'));
      const saved = await state();
      assert.deepEqual([saved.total_xp, saved.weekly_xp, saved.weekly_xp_week, saved.crowns, saved.streak,
        saved.perfect_lessons, saved.receipts], ['60', '60', '2026-11-02', 1, 1, 1, 1]);
    });

    await t.test('intentos distintos concurrentes cruzan de semana sin perder premios ni bajar el record', async () => {
      now = '2026-11-09T05:21:00.000Z';
      const [second, third] = await Promise.all([attempts.start(uid, 1), attempts.start(uid, 1)]);
      assert.notEqual(second.attemptId, third.attemptId);
      const [lower, same] = await Promise.all([
        attempts.complete(uid, second.attemptId, retry), attempts.complete(uid, third.attemptId, perfect),
      ]);
      assert.deepEqual([lower.score, lower.xpEarned, same.xpEarned], [50, 17, 20]);
      assert.equal(lower.isPerfect, false);
      assert.equal(lower.progress.isPerfect, true);
      assert.equal(lower.progress.bestScore, 60);
      assert.equal(lower.firstCompletion, false);
      const saved = await state();
      assert.deepEqual([saved.total_xp, saved.weekly_xp, saved.weekly_xp_week, saved.crowns, saved.streak,
        saved.perfect_lessons, saved.receipts, saved.progress[0].times_completed], ['97', '37', '2026-11-09', 1, 2, 1, 3, 3]);
      const restarted = new LessonAttempts(new PostgresLessonCompletionStore(pool), syntheticLessonCatalog, () => new Date(now));
      assert.deepEqual(await restarted.complete(uid, first.attemptId,
        perfect.map(({ exerciseId, optionId }) => ({ optionId, exerciseId }))), firstReceipt);
      await assert.rejects(restarted.complete(uid, first.attemptId, retry), { code: 'attempt_conflict' });
      assert.deepEqual(await state(), saved);
    });

    await t.test('vence sin recibo y revierte progreso y XP si falla el ultimo INSERT', async () => {
      const pending = await attempts.start(uid, 1);
      now = pending.expiresAt;
      const before = await state();
      await assert.rejects(attempts.complete(uid, pending.attemptId, perfect), { code: 'attempt_expired' });
      assert.deepEqual(await state(), before);

      const next = await attempts.start(uid, 1);
      await pool.query(`CREATE FUNCTION fail_trial_receipt() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN RAISE EXCEPTION 'synthetic receipt failure'; END $$;
        CREATE TRIGGER fail_trial_receipt BEFORE INSERT ON lesson_completion_receipts
        FOR EACH ROW EXECUTE FUNCTION fail_trial_receipt()`);
      await assert.rejects(attempts.complete(uid, next.attemptId, perfect), { code: 'P0001' });
      assert.deepEqual(await state(), before);
      await pool.query('DROP TRIGGER fail_trial_receipt ON lesson_completion_receipts');
      const recovered = await attempts.complete(uid, next.attemptId, perfect);
      assert.equal(recovered.progress.timesCompleted, 4);
      assert.equal((await state()).total_xp, '117');
      assert.deepEqual(await state(other), untouched);
      assert.equal((await pool.query('SELECT count(*)::int AS total FROM lesson_progress_snapshots')).rows[0].total, 0);
    });

    await t.test('el escritor conserva la precision de saldos BIGINT y no toca otra cuenta', async () => {
      const ownerBefore = await state();
      await pool.query(`UPDATE lesson_completion_accounts SET total_xp = $2, weekly_xp = $3,
        weekly_xp_week = '2026-11-09' WHERE user_id = $1`, [other, '9007199254740993', '9007199254740992']);
      const attempt = await attempts.start(otherUid, 1);
      const receipt = await attempts.complete(otherUid, attempt.attemptId, perfect);
      assert.equal(receipt.xpEarned, 60);
      const after = await state(other);
      assert.equal(after.total_xp, '9007199254741053');
      assert.equal(after.weekly_xp, '9007199254741052');
      assert.deepEqual(await attempts.complete(otherUid, attempt.attemptId, perfect), receipt);
      assert.deepEqual(await state(other), after);
      assert.deepEqual(await state(), ownerBefore);
    });
  } finally {
    try {
      await pool.end();
      await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    } finally {
      await admin.end();
    }
  }
});
