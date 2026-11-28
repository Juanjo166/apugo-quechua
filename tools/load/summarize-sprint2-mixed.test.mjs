import assert from 'node:assert/strict';
import test from 'node:test';
import { evaluateTopology } from './summarize-sprint2-mixed.mjs';

const start = { time: '2026-11-23T12:00:00-05:00' };
const finish = { time: '2026-11-23T12:15:35-05:00', code: 0 };
const samples = [{ maxima: { 3181: 10, 3182: 9 }, totalMax: 17 }];

function fixture() {
  const metrics = { vus: { max: 300 } };
  for (const [route, count] of [['', 270000], ['catalog', 202500], ['progress', 67500]]) {
    const tags = `plateau:measured${route ? `,route:${route}` : ''}`;
    metrics[`mixed_invalid{${tags}}`] = { passes: 0, fails: count };
    metrics[`http_req_duration{${tags}}`] = { 'p(95)': 25, 'p(99)': 40 };
    if (route) for (const port of [3181, 3182]) {
      metrics[`mixed_valid{${tags},replica:${port}}`] = { count: count / 2 };
    }
  }
  return metrics;
}

test('reports the steady plateau and the simultaneous connection maximum', () => {
  const result = evaluateTopology(2, start, finish, fixture(), samples);
  assert.equal(result.verdict, 'passed');
  assert.equal(result.overall.requests, 270000);
  assert.equal(result.byReplica[3182].validRequests.progress, 33750);
  assert.equal(result.maxObservedConnections, 17);
});

test('does not certify an aborted plateau or missing PostgreSQL evidence', () => {
  assert.equal(evaluateTopology(2, start, { ...finish, time: '2026-11-23T12:05:00-05:00' }, fixture(), samples)
    .verdict, 'incomplete');
  assert.equal(evaluateTopology(2, start, finish, fixture(), []).verdict, 'missing-postgres-samples');
});

test('counts true Rate samples as failures and rejects exactly 1 percent', () => {
  const metrics = fixture();
  metrics['mixed_invalid{plateau:measured,route:progress}'] = { passes: 675, fails: 66825 };
  const result = evaluateTopology(2, start, finish, metrics, samples);
  assert.equal(result.byRoute.progress.invalidPercent, 1);
  assert.equal(result.verdict, 'failed');
});

test('recognizes legacy k6 thresholds without inventing an exit code', () => {
  const metrics = fixture();
  const finishWithoutCode = { time: finish.time };
  assert.equal(evaluateTopology(2, start, finishWithoutCode, metrics, samples).verdict, 'unverified');
  for (const [key, metric] of Object.entries(metrics)) {
    if (key.startsWith('mixed_invalid')) metric.thresholds = { 'rate<0.01': false };
    if (key.startsWith('http_req_duration')) metric.thresholds = { 'p(95)<=3000': false };
    if (key.startsWith('mixed_valid')) metric.thresholds = { 'count>0': false };
  }
  metrics.mixed_invalid = { thresholds: { 'rate<0.05': false } };
  const result = evaluateTopology(2, start, finishWithoutCode, metrics, samples);
  assert.equal(result.verdict, 'passed-metrics-exit-unrecorded');
  assert.equal(result.k6ExitCode, null);
  assert.equal(evaluateTopology(2, start, { ...finish, code: 99 }, metrics, samples).verdict, 'failed');
});
