import { check, sleep } from 'k6';
import exec from 'k6/execution';
import http from 'k6/http';
import { Rate } from 'k6/metrics';

const base = 'http://127.0.0.1:3002';
const catalog = base + '/api/v1/catalog/lessons';
const profile = __ENV.APUGO_LOAD_PROFILE || 'smoke';
const profiles = {
  smoke: { max: 1, ramp: '2s', hold: '8s' },
  eq01: { max: 200, ramp: '60s', hold: '2m' },
  extended: { max: 2000, ramp: '60s', hold: '1m' },
};
const plan = profiles[profile];
if (!Object.hasOwn(profiles, profile) || __ENV.APUGO_CONFIRM_LOCAL_LOAD !== 'local-catalog') {
  throw new Error('Confirma el ensayo local y usa smoke, eq01 o extended.');
}

const stages = (profile === 'extended' ? [200, 300, 500, 1000, 1500, 2000] : [plan.max])
  .flatMap(target => [{ target, duration: plan.ramp }, { target, duration: plan.hold }]);
const failed = new Rate('catalog_invalid');

export const options = {
  scenarios: {
    catalog: { executor: 'ramping-vus', startVUs: 0, gracefulRampDown: '5s',
      stages: [...stages, { target: 0, duration: '5s' }] },
  },
  thresholds: {
    catalog_invalid: [{ threshold: 'rate<0.05', abortOnFail: true, delayAbortEval: '10s' }],
    'catalog_invalid{plateau:measured}': [{ threshold: 'rate<0.01', abortOnFail: true, delayAbortEval: '10s' }],
    'http_req_duration{plateau:measured}': ['p(95)<=2000'],
    'http_reqs{plateau:measured}': ['count>0'],
  },
  summaryTrendStats: ['avg', 'med', 'p(95)', 'p(99)', 'max'],
};

function valid(response) {
  if (response.status !== 200) return false;
  try {
    const rows = response.json('data');
    return Array.isArray(rows) && rows.length === 30 &&
      rows.every((row, i) => row && row.id === i + 1 && typeof row.title === 'string');
  } catch {
    return false;
  }
}

export function setup() {
  const response = http.get(catalog, { redirects: 0, timeout: '5s' });
  if (!valid(response)) throw new Error('Catalogo local no disponible: verifica NestJS y las migraciones.');
}

export default function () {
  const elapsed = Date.now() - exec.scenario.startTime;
  // Only the first plateau is the EQ-01 comparison in the gradual profile.
  const start = profile === 'smoke' ? 2000 : 60000;
  const end = start + (profile === 'eq01' ? 120000 : profile === 'smoke' ? 8000 : 60000);
  const tags = { plateau: elapsed >= start && elapsed < end ? 'measured' : 'other',
    stage: String(Math.min(stages.length, Math.floor(elapsed / (profile === 'smoke' ? 10000 : 60000)))) };
  const response = http.get(catalog, { redirects: 0, timeout: '5s', tags });
  const ok = check(response, { 'catalogo contiene las 30 lecciones': valid }, tags);
  failed.add(!ok, tags);
  sleep(1);
}
