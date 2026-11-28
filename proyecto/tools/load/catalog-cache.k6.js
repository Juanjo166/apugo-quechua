import { sleep } from 'k6';
import http from 'k6/http';
import { Counter, Rate } from 'k6/metrics';

if (__ENV.APUGO_CONFIRM_LOCAL_LOAD !== 'local-catalog-cache') {
  throw new Error('Confirma la prueba local con APUGO_CONFIRM_LOCAL_LOAD=local-catalog-cache.');
}

const catalog = 'http://127.0.0.1:3002/api/v1/catalog/lessons';
const invalid = new Rate('catalog_invalid');
const hitRate = new Rate('catalog_hit_rate');
const hits = new Counter('catalog_hits');
const misses = new Counter('catalog_misses');

export const options = {
  stages: [
    { duration: '5s', target: 10 }, { duration: '5s', target: 10 },
    { duration: '5s', target: 25 }, { duration: '5s', target: 25 },
    { duration: '5s', target: 50 }, { duration: '45s', target: 50 },
    { duration: '3s', target: 0 },
  ],
  thresholds: {
    catalog_invalid: [{ threshold: 'rate<0.01', abortOnFail: true, delayAbortEval: '10s' }],
    catalog_hit_rate: ['rate>=0.95'],
    catalog_misses: ['count>0'],
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<=2000'],
  },
  summaryTrendStats: ['avg', 'p(95)', 'p(99)'],
};

function valid(response) {
  if (response.status !== 200) return false;
  const cache = response.headers['X-Catalog-Cache'];
  if (cache !== 'HIT' && cache !== 'MISS') return false;
  try {
    const rows = response.json('data');
    return Array.isArray(rows) && rows.length === 30 &&
      rows.every((row, index) => row?.id === index + 1 && typeof row.title === 'string');
  } catch {
    return false;
  }
}

export default function () {
  const response = http.get(catalog, { redirects: 0, timeout: '5s' });
  const ok = valid(response);
  const status = response.headers['X-Catalog-Cache'];
  invalid.add(!ok);
  hitRate.add(ok && status === 'HIT');
  hits.add(ok && status === 'HIT' ? 1 : 0);
  misses.add(ok && status === 'MISS' ? 1 : 0);
  sleep(1);
}
