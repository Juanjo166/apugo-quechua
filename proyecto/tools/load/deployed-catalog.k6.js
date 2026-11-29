import { sleep } from 'k6';
import execution from 'k6/execution';
import http from 'k6/http';
import { Counter, Rate, Trend } from 'k6/metrics';

// Sprint 3: mismo perfil de 6 mesetas (200 a 2000 VU) contra la API publicada.
// Solo se ejecuta con confirmacion explicita y contra un origen HTTPS propio.
if (__ENV.APUGO_CONFIRM_DEPLOYED_LOAD !== 'deployed-catalog') {
  throw new Error('Este ensayo requiere APUGO_CONFIRM_DEPLOYED_LOAD=deployed-catalog.');
}
const origin = __ENV.APUGO_TARGET_URL ?? '';
if (!/^https:\/\/[a-z0-9.-]+(?::\d+)?$/.test(origin)) {
  throw new Error('APUGO_TARGET_URL debe ser un origen HTTPS sin ruta.');
}
const catalogUrl = `${origin}/api/v1/catalog/lessons`;
const profile = __ENV.APUGO_K6_PROFILE === 'smoke' ? 'smoke' : 'full';

const targets = profile === 'smoke' ? [20] : [200, 300, 500, 1000, 1500, 2000];
const durationMs = 60_000;
const invalid = new Rate('catalog_invalid');
const finalPlateauVus = new Trend('final_plateau_vus');
// SDD-010: origen de cada respuesta (HIT memoria, REDIS, MISS PostgreSQL).
const cacheHit = new Counter('catalog_cache_hit');
const cacheRedis = new Counter('catalog_cache_redis');
const cacheMiss = new Counter('catalog_cache_miss');

export const options = {
  stages: [...targets.flatMap(target => [{ target, duration: '60s' }, { target, duration: '60s' }]),
    { target: 0, duration: '5s' }],
  thresholds: {
    catalog_invalid: [{ threshold: 'rate<0.05', abortOnFail: true, delayAbortEval: '20s' }],
    ...Object.fromEntries(targets.flatMap(target => [
      [`catalog_invalid{plateau:${target}}`, ['rate<0.01']],
      [`http_req_duration{plateau:${target}}`, ['p(95)<=2000']],
      [`http_reqs{plateau:${target}}`, ['count>0']],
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
  const response = http.get(catalogUrl, { timeout: '10s', redirects: 0, tags });
  let valid = false;
  if (response.status === 200) {
    try {
      const rows = response.json('data');
      valid = Array.isArray(rows) && rows.length === 30 && rows.every((row, i) => row?.id === i + 1);
    } catch { /* Invalid JSON counts as an error. */ }
  }
  const source = response.headers['X-Catalog-Cache'];
  if (source === 'HIT') cacheHit.add(1);
  else if (source === 'REDIS') cacheRedis.add(1);
  else if (source === 'MISS') cacheMiss.add(1);
  invalid.add(!valid, tags);
  sleep(1);
}
