import { sleep } from 'k6';
import execution from 'k6/execution';
import http from 'k6/http';
import { Rate, Trend } from 'k6/metrics';

if (__ENV.APUGO_CONFIRM_LOCAL_LOAD !== 'local-catalog-cache') {
  throw new Error('Este ensayo requiere confirmacion explicita y solo apunta a loopback.');
}

const targets = [200, 300, 500, 1000, 1500, 2000];
const durationMs = 60_000;
const invalid = new Rate('catalog_invalid');
const finalPlateauVus = new Trend('final_plateau_vus');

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
    final_plateau_vus: ['max>=2000'],
  },
  summaryTrendStats: ['avg', 'p(95)', 'p(99)'],
};

export default function () {
  const stage = Math.floor((Date.now() - execution.scenario.startTime) / durationMs);
  const plateau = stage % 2 === 1 ? targets[Math.floor(stage / 2)] : undefined;
  if (plateau === 2000) finalPlateauVus.add(execution.instance.vusActive);
  const tags = { plateau: String(plateau ?? 'ramp') };
  const response = http.get('http://127.0.0.1:3002/api/v1/catalog/lessons', { timeout: '5s', redirects: 0, tags });
  let valid = false;
  if (response.status === 200) {
    try {
      const rows = response.json('data');
      valid = Array.isArray(rows) && rows.length === 30 && rows.every((row, i) => row?.id === i + 1);
    } catch { /* Invalid JSON counts as an error. */ }
  }
  invalid.add(!valid, tags);
  sleep(1);
}
