'use strict';

const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { createRequire } = require('node:module');
const { test } = require('node:test');
const { initializeTestEnvironment } = require('@firebase/rules-unit-testing');
const { disableNetwork, doc, enableNetwork, getDocFromCache, getDocFromServer, increment,
  setDoc, Timestamp, updateDoc, writeBatch } = require('firebase/firestore');
const { Pool } = createRequire(require.resolve('../../backend/package.json'))('pg');

const projectId = 'demo-apugo-cutover';
const uid = 'synthetic-cutover-owner';
const control = 'synthetic-cutover-control';
const answers = [{ exerciseId: 'item-1', optionId: 'a' }, { exerciseId: 'item-2', optionId: 'b' }, { exerciseId: 'item-3', optionId: 'c' }];
const denied = { code: 'permission-denied' };

test('corte aislado: bloquea cola antigua, concilia saldo y recupera sin reabrir Firestore', { timeout: 60_000 }, async () => {
  const databaseUrl = new URL(process.env.TEST_DATABASE_URL ?? '');
  assert.equal(databaseUrl.protocol, 'postgresql:');
  assert.equal(databaseUrl.hostname, '127.0.0.1', 'Solo PostgreSQL local de pruebas.');
  assert.ok(databaseUrl.port && !databaseUrl.search && !databaseUrl.hash, 'Usa puerto explicito y sin parametros.');
  const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST ?? '';
  const endpoint = /^127\.0\.0\.1:(\d{1,5})$/.exec(firestoreHost);
  assert.ok(endpoint && endpoint[0] === firestoreHost && Number(endpoint[1]) > 0 && Number(endpoint[1]) <= 65535,
    'Ejecuta la prueba con Firestore Emulator en loopback.');
  const env = await initializeTestEnvironment({ projectId, firestore: { host: '127.0.0.1', port: Number(endpoint[1]) } });
  const schema = `apugo_test_${randomUUID().replaceAll('-', '')}`;
  const admin = new Pool({ connectionString: databaseUrl.href, max: 1, connectionTimeoutMillis: 3000 });
  const pool = new Pool({ connectionString: databaseUrl.href, options: `-c search_path=${schema}`, max: 3 });
  try {
    const { migrate } = await import('../../backend/dist/infrastructure/migrations.js');
    const { LessonAttempts } = await import('../../backend/dist/modules/lesson-completion/application/lesson-attempts.js');
    const { PostgresLessonCompletionStore } = await import('../../backend/dist/modules/lesson-completion/infrastructure/postgres-lesson-completion.store.js');
    const { syntheticLessonCatalog } = await import('../../backend/dist/modules/lesson-completion/infrastructure/synthetic-lesson-exercises.js');
    await admin.query(`CREATE SCHEMA "${schema}"`);
    await migrate(pool);
    const userId = randomUUID();
    await pool.query('INSERT INTO app_users (id, firebase_uid) VALUES ($1,$2)', [userId, uid]);
    let now = new Date('2026-11-11T13:00:00Z');
    const service = () => new LessonAttempts(new PostgresLessonCompletionStore(pool), syntheticLessonCatalog, () => now);
    await assert.rejects(service().start(uid, 1), { code: 'trial_disabled' });

    const lastActivityAt = Timestamp.fromDate(new Date('2026-11-10T13:00:00Z'));
    const initialProgress = { isCompleted: true, bestScore: 120, timesCompleted: 2, progressPercent: 1,
      lastCompletedAt: lastActivityAt, isPerfect: false };
    const profile = { totalXp: 500, weeklyXp: 100, weeklyXpWeek: '2026-11-09', crowns: 1, streak: 2,
      perfectLessons: 0, lastActivityAt, lessonsProgress: { 1: initialProgress } };
    const rank = { displayName: 'Ensayo', totalXp: 500, weeklyXp: 100, weeklyXpWeek: '2026-11-09', streak: 2, crowns: 1 };
    const legacy = env.authenticatedContext(uid).firestore();
    const owner = doc(legacy, 'users', uid);
    const leaderboard = doc(legacy, 'leaderboard', uid);
    const fence = doc(legacy, 'lessonCutoverFences', uid);
    await setDoc(owner, profile);
    await setDoc(leaderboard, rank);
    await assert.rejects(setDoc(fence, { phase: 'frozen' }), denied);
    const legacyBatch = () => writeBatch(legacy).update(owner, { totalXp: increment(10), weeklyXp: increment(10) })
      .update(leaderboard, { totalXp: increment(10), weeklyXp: increment(10) });
    await legacyBatch().commit();
    await getDocFromServer(owner);
    await disableNetwork(legacy);
    const queued = assert.rejects(legacyBatch().commit(), denied);
    const optimistic = await getDocFromCache(owner);
    assert.equal(optimistic.metadata.hasPendingWrites, true);
    assert.equal(optimistic.data().totalXp, 520);

    await env.withSecurityRulesDisabled(ctx => setDoc(doc(ctx.firestore(), 'lessonCutoverFences', uid), { phase: 'frozen' }));
    await enableNetwork(legacy);
    await queued;
    await assert.rejects(updateDoc(owner, { 'lessonsProgress.1.bestScore': 999 }), denied);
    await assert.rejects(updateDoc(owner, { streak: 99 }), denied);
    await assert.rejects(setDoc(owner, profile), denied);
    await assert.rejects(updateDoc(leaderboard, { totalXp: 999 }), denied);
    await assert.rejects(getDocFromServer(fence), denied);
    const frozen = (await getDocFromServer(owner)).data();
    const frozenRanking = (await getDocFromServer(leaderboard)).data();
    assert.deepEqual(frozen, { ...profile, totalXp: 510, weeklyXp: 110 });
    assert.deepEqual(frozenRanking, { ...rank, totalXp: 510, weeklyXp: 110 });

    // Un proceso privilegiado no obedece las reglas: demostrarlo en una cuenta de control.
    const unfenced = env.authenticatedContext(control).firestore();
    await setDoc(doc(unfenced, 'users', control), { totalXp: 1 });
    await updateDoc(doc(unfenced, 'users', control), { totalXp: 2 });
    await env.withSecurityRulesDisabled(async ctx => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'lessonCutoverFences', control), { phase: 'frozen' });
      await updateDoc(doc(db, 'users', control), { totalXp: 3 });
    });
    assert.equal((await getDocFromServer(doc(unfenced, 'users', control))).data().totalXp, 3);
    await assert.rejects(updateDoc(doc(unfenced, 'users', control), { totalXp: 4 }), denied);

    // Transferencia de prueba: solo campos sinteticos; saldo e historial se copian por separado.
    const seed = await pool.connect();
    try {
      await seed.query('BEGIN');
      await seed.query(`INSERT INTO lesson_completion_accounts
        (user_id, source_updated_at, total_xp, weekly_xp, weekly_xp_week, crowns, streak, perfect_lessons, last_activity_at)
        VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`, [userId, now, frozen.totalXp, frozen.weeklyXp, frozen.weeklyXpWeek,
        frozen.crowns, frozen.streak, frozen.perfectLessons, frozen.lastActivityAt.toDate()]);
      const p = frozen.lessonsProgress[1];
      await seed.query(`INSERT INTO lesson_completion_progress
        (user_id, lesson_id, is_completed, best_score, times_completed, progress_percent, last_completed_at, is_perfect)
        VALUES ($1,1,$2,$3,$4,$5,$6,$7)`, [userId, p.isCompleted, p.bestScore, p.timesCompleted, p.progressPercent,
        p.lastCompletedAt.toDate(), p.isPerfect]);
      await seed.query('COMMIT');
    } catch (error) {
      await seed.query('ROLLBACK');
      throw error;
    } finally {
      seed.release();
    }
    const sqlState = async () => (await pool.query(`SELECT total_xp, weekly_xp, crowns, streak, perfect_lessons,
      p.best_score, p.times_completed, p.is_perfect, (SELECT count(*)::int FROM lesson_completion_receipts) AS receipts
      FROM lesson_completion_accounts a JOIN lesson_completion_progress p USING (user_id) WHERE user_id = $1 AND lesson_id = 1`, [userId])).rows[0];
    assert.deepEqual(await sqlState(), { total_xp: '510', weekly_xp: '110', crowns: 1, streak: 2, perfect_lessons: 0,
      best_score: 120, times_completed: 2, is_perfect: false, receipts: 0 });
    const attempt = await service().start(uid, 1);
    const receipt = await service().complete(uid, attempt.attemptId, answers);
    assert.equal(receipt.xpEarned, 20);
    await pool.query("UPDATE app_users SET status = 'inactive' WHERE id = $1", [userId]);
    await assert.rejects(service().start(uid, 1), { code: 'account_inactive' });
    await assert.rejects(service().complete(uid, attempt.attemptId, answers), { code: 'account_inactive' });
    await assert.rejects(legacyBatch().commit(), denied);

    // Recuperar hacia adelante conservando los recibos, sin reactivar al escritor antiguo.
    now = new Date('2026-11-11T14:00:00Z');
    await pool.query("UPDATE app_users SET status = 'active' WHERE id = $1", [userId]);
    assert.deepEqual(await service().complete(uid, attempt.attemptId, answers), receipt);
    assert.deepEqual(await sqlState(), { total_xp: '530', weekly_xp: '130', crowns: 1, streak: 3, perfect_lessons: 1,
      best_score: 120, times_completed: 3, is_perfect: true, receipts: 1 });
    await assert.rejects(legacyBatch().commit(), denied);
    assert.deepEqual((await getDocFromServer(owner)).data(), frozen);
    assert.deepEqual((await getDocFromServer(leaderboard)).data(), frozenRanking);
  } finally {
    try {
      await env.cleanup();
      await pool.end();
      await admin.query(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    } finally {
      await admin.end();
    }
  }
});
