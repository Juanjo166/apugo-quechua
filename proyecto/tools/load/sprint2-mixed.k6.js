import { sleep } from 'k6';
import exec from 'k6/execution';
import http from 'k6/http';
import { Counter, Rate } from 'k6/metrics';

const base = 'http://127.0.0.1:3180/api/v1';
const routes = { catalog: '/catalog/lessons', progress: '/progress/lessons' };
const profile = __ENV.APUGO_LOAD_PROFILE || 'smoke';
const replicas = __ENV.APUGO_LOAD_REPLICAS;
if (__ENV.APUGO_CONFIRM_LOCAL_LOAD !== 'local-mixed' || !['smoke', 'eq03'].includes(profile) || !['1', '2'].includes(replicas)) {
  throw new Error('Usa confirmacion local-mixed, perfil smoke/eq03 y 1/2 replicas.');
}

const smoke = profile === 'smoke';
const rampMs = smoke ? 2000 : 30000;
const holdMs = smoke ? 8000 : 900000;
const users = smoke ? 4 : 300;
const invalid = new Rate('mixed_invalid');
const served = new Counter('mixed_valid');

export const options = {
  scenarios: { mixed: { executor: 'ramping-vus', startVUs: 0, gracefulRampDown: '5s',
    stages: [{ duration: `${rampMs}ms`, target: users }, { duration: `${holdMs}ms`, target: users },
      { duration: '5s', target: 0 }] } },
  thresholds: {
    mixed_invalid: [{ threshold: 'rate<0.05', abortOnFail: true, delayAbortEval: '5s' }],
    'mixed_invalid{plateau:measured}': ['rate<0.01'],
    'http_req_duration{plateau:measured}': ['p(95)<=3000'],
    ...Object.fromEntries(Object.keys(routes).flatMap(route => [
      [`mixed_invalid{plateau:measured,route:${route}}`, ['rate<0.01']],
      [`http_req_duration{plateau:measured,route:${route}}`, ['p(95)<=3000']],
      ...Array.from({ length: Number(replicas) }, (_, i) =>
        [`mixed_valid{plateau:measured,route:${route},replica:${3181 + i}}`, ['count>0']]),
    ])),
  },
  summaryTrendStats: ['avg', 'med', 'p(95)', 'p(99)', 'max'],
};

function get(route, user, plateau) {
  const headers = route === 'progress' ? { Authorization: `Bearer apugo-eq03-user-${user}` } : {};
  return http.get(base + routes[route], { headers, redirects: 0, timeout: '5s', tags: { route, plateau } });
}

function valid(response, route, user) {
  if (response.status !== 200 || response.headers['X-Apugo-Eq03-Replicas'] !== replicas ||
    !['3181', ...(replicas === '2' ? ['3182'] : [])].includes(response.headers['X-Apugo-Eq03-Replica'])) return false;
  try {
    const data = response.json('data');
    if (route === 'catalog') return Array.isArray(data) && data.length === 30 &&
      data.every((row, i) => row.id === i + 1 && typeof row.title === 'string');
    const lesson = data.lessons[0];
    return data.source === 'firestore_snapshot' && data.lessons.length === 1 &&
      lesson.lessonId === (user - 1) % 30 + 1 && lesson.isCompleted === true && lesson.bestScore === 20;
  } catch {
    return false;
  }
}

export function setup() {
  for (const route of Object.keys(routes)) {
    for (let i = 0; i < Number(replicas); i++) {
      if (!valid(get(route, 1, 'setup'), route, 1)) throw new Error(`Preflight fallido: ${route}.`);
    }
  }
}

export default function () {
  const start = Date.now();
  const elapsed = start - exec.scenario.startTime;
  const plateau = elapsed >= rampMs && elapsed < rampMs + holdMs ? 'measured' : 'other';
  const user = exec.vu.idInTest;
  const route = (user + exec.vu.iterationInScenario) % 4 === 0 ? 'progress' : 'catalog';
  const response = get(route, user, plateau);
  const tags = { route, plateau };
  const ok = valid(response, route, user);
  invalid.add(!ok, tags);
  if (ok) served.add(1, { ...tags, replica: response.headers['X-Apugo-Eq03-Replica'] });
  sleep(Math.max(0, 1000 - (Date.now() - start)) / 1000);
}
