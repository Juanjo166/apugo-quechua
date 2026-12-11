import { check, sleep } from 'k6';
import execution from 'k6/execution';
import http from 'k6/http';
import { Counter, Rate, Trend } from 'k6/metrics';

// Escalabilidad de escritura (criterios 8 y 9): cada iteracion guarda XP en
// PostgreSQL. Solo contra laboratorios con cuentas sinteticas, nunca produccion:
//   write-scale      local, backend/test/write-scale-lab.manual.mjs
//   write-scale-aws  balanceador interno de infra/aws/lab
const confirm = __ENV.APUGO_CONFIRM_LOCAL_LOAD;
const allowed = {
  'write-scale': /^http:\/\/(127\.0\.0\.1|host\.docker\.internal):3190$/,
  'write-scale-aws': /^http:\/\/internal-apugo-writelab-\d+\.us-east-2\.elb\.amazonaws\.com$/,
}[confirm];
if (!allowed) {
  throw new Error('Este ensayo requiere APUGO_CONFIRM_LOCAL_LOAD=write-scale o write-scale-aws.');
}
const origin = __ENV.APUGO_WRITE_TARGET ?? 'http://127.0.0.1:3190';
if (!allowed.test(origin)) {
  throw new Error('APUGO_WRITE_TARGET debe ser un laboratorio de escritura.');
}
const api = `${origin}/api/v1`;
const profile = __ENV.APUGO_K6_PROFILE === 'smoke' ? 'smoke' : 'full';
const targets = profile === 'smoke' ? [20] : [250, 500, 1000, 2000];
const durationMs = 60_000;

const failed = new Rate('write_flow_failed');
const lessonFlow = new Trend('lesson_flow_duration', true);
const xpCredited = new Counter('xp_credited');
const finalPlateauVus = new Trend('final_plateau_vus');

export const options = {
  stages: [...targets.flatMap(target => [{ target, duration: '60s' }, { target, duration: '60s' }]),
    { target: 0, duration: '5s' }],
  thresholds: {
    write_flow_failed: [{ threshold: 'rate<0.05', abortOnFail: true, delayAbortEval: '20s' }],
    ...Object.fromEntries(targets.flatMap(target => [
      [`write_flow_failed{plateau:${target}}`, ['rate<0.01']],
      [`http_req_duration{plateau:${target}}`, ['p(95)<=2000']],
    ])),
    final_plateau_vus: [`max>=${targets[targets.length - 1]}`],
  },
  summaryTrendStats: ['avg', 'p(95)', 'p(99)'],
};

export default function () {
  const stage = Math.floor((Date.now() - execution.scenario.startTime) / durationMs);
  const plateau = stage % 2 === 1 ? targets[Math.floor(stage / 2)] : undefined;
  if (plateau === targets[targets.length - 1]) finalPlateauVus.add(execution.instance.vusActive);
  const tags = { plateau: String(plateau ?? 'ramp') };
  const user = ((__VU - 1) % 2000) + 1;
  const params = name => ({
    headers: { Authorization: `Bearer apugo-s3-user-${user}`, 'Content-Type': 'application/json' },
    timeout: '10s', tags: { ...tags, name },
  });

  let ok = true;
  if (__ITER === 0) {
    const alias = http.post(`${api}/leaderboard/profile`, JSON.stringify({ displayName: `Estudiante ${user}` }),
      params('profile'));
    ok = check(alias, { 'alias 200': r => r.status === 200 });
  }

  const started = Date.now();
  const lessonId = 1 + Math.floor(Math.random() * 30);
  const attempt = http.post(`${api}/lessons/${lessonId}/attempts`, null, params('start'));
  ok = check(attempt, { 'intento 201': r => r.status === 201 }) && ok;
  if (attempt.status === 201) {
    const attemptId = attempt.json('data.attemptId');
    const correctFirstTry = Math.floor(Math.random() * 9);
    const done = http.post(`${api}/lesson-attempts/${attemptId}/complete`,
      JSON.stringify({ result: { correctFirstTry } }), params('complete'));
    const confirmed = check(done, { 'recibo 200': r => r.status === 200 });
    ok = confirmed && ok;
    if (confirmed) {
      lessonFlow.add(Date.now() - started, tags);
      xpCredited.add(done.json('data.xpEarned'));
    }
  }

  const ranking = http.get(`${api}/leaderboard?period=weekly&limit=10`, params('leaderboard'));
  ok = check(ranking, { 'ranking 200': r => r.status === 200 && Array.isArray(r.json('data.entries')) }) && ok;

  failed.add(!ok, tags);
  // El backend limita a 20 intentos por usuario por minuto (anti-abuso). Una
  // leccion cada ~3 s por usuario (~15/min) sigue muy por encima del uso real.
  sleep(3);
}
