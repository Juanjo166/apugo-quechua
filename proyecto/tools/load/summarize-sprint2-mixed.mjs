import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const targetVus = 300;
const minimumSeconds = 30 + 900;

function measured(metrics, route) {
  const tags = `plateau:measured${route ? `,route:${route}` : ''}`;
  const errors = metrics[`mixed_invalid{${tags}}`];
  const latency = metrics[`http_req_duration{${tags}}`];
  // Rate.passes counts true values: this metric records true for invalid responses.
  const requests = errors ? errors.passes + errors.fails : 0;
  return {
    requests,
    invalid: errors?.passes ?? 0,
    invalidPercent: requests ? errors.passes * 100 / requests : null,
    p95Ms: latency?.['p(95)'] ?? null,
    p99Ms: latency?.['p(99)'] ?? null,
  };
}

export function evaluateTopology(replicas, start, finish, metrics, samples) {
  const elapsedSeconds = (Date.parse(finish.time) - Date.parse(start?.time)) / 1000;
  const overall = measured(metrics);
  const byRoute = Object.fromEntries(['catalog', 'progress'].map(route => [route, measured(metrics, route)]));
  const byReplica = Object.fromEntries(Array.from({ length: replicas }, (_, i) => {
    const port = 3181 + i;
    const requests = Object.fromEntries(['catalog', 'progress'].map(route => [route,
      metrics[`mixed_valid{plateau:measured,route:${route},replica:${port}}`]?.count ?? 0]));
    const connections = samples.length ? Math.max(...samples.map(sample => sample.maxima[port] ?? 0)) : null;
    return [port, { validRequests: requests, maxObservedConnections: connections }];
  }));
  const maximumVus = metrics.vus?.max ?? null;
  const sustained = elapsedSeconds >= minimumSeconds && maximumVus === targetVus;
  const hasRouteCoverage = Object.values(byReplica).every(replica =>
    Object.values(replica.validRequests).every(count => count > 0));
  const thresholdsMet = [overall, ...Object.values(byRoute)].every(stats =>
    stats.requests > 0 && Number.isFinite(stats.p95Ms) && stats.p95Ms <= 3000 && stats.invalidPercent < 1);
  // k6's legacy JSON marks breached thresholds true, not passed thresholds.
  const expectedThresholds = [
    ['mixed_invalid', 'rate<0.05'],
    ...['', ',route:catalog', ',route:progress'].flatMap(route => [
      [`mixed_invalid{plateau:measured${route}}`, 'rate<0.01'],
      [`http_req_duration{plateau:measured${route}}`, 'p(95)<=3000'],
    ]),
    ...Object.keys(byReplica).flatMap(port => ['catalog', 'progress'].map(route =>
      [`mixed_valid{plateau:measured,route:${route},replica:${port}}`, 'count>0'])),
  ];
  const k6ThresholdsMet = expectedThresholds.every(([metric, threshold]) =>
    metrics[metric]?.thresholds?.[threshold] === false);
  let verdict;
  if (!sustained) verdict = 'incomplete';
  else if ((finish.code != null && finish.code !== 0) || !hasRouteCoverage || !thresholdsMet) verdict = 'failed';
  else if (!samples.length) verdict = 'missing-postgres-samples';
  else if (finish.code == null) verdict = k6ThresholdsMet ? 'passed-metrics-exit-unrecorded' : 'unverified';
  else verdict = 'passed';
  return {
    replicas, k6ExitCode: finish.code ?? null, elapsedSeconds: Number.isFinite(elapsedSeconds) ? elapsedSeconds : null,
    maximumVus, overall, byRoute, byReplica, postgresSamples: samples.length,
    maxObservedConnections: samples.length ? Math.max(...samples.map(sample => sample.totalMax)) : null,
    verdict,
  };
}

function jsonLines(text) {
  return text.split(/\r?\n/).filter(line => line.startsWith('{')).map(line => JSON.parse(line));
}

async function analyzeRun(directory) {
  const read = file => readFile(resolve(directory, file), 'utf8');
  const events = jsonLines(await read('status.jsonl'));
  const runs = [];
  for (const replicas of [1, 2]) {
    const own = events.filter(event => event.replicas === replicas);
    const status = own.at(-1)?.event ?? 'pending';
    const finish = own.find(event => event.event === 'finished');
    if (!finish) {
      runs.push({ replicas, status });
      continue;
    }
    const summary = await read(`${replicas}-summary.json`).catch(error => {
      if (error.code === 'ENOENT' && finish.code !== 0) return '{}';
      throw error;
    });
    const metrics = JSON.parse(summary).metrics ?? {};
    const samples = jsonLines(await read(`${replicas}-lab.log`));
    runs.push({ status, ...evaluateTopology(replicas, own.find(event => event.event === 'running'), finish, metrics, samples) });
  }
  return { complete: events.some(event => event.event === 'complete'), runs };
}

if (process.argv[1] && pathToFileURL(resolve(process.argv[1])).href === import.meta.url) {
  if (!process.argv[2]) throw new Error('Uso: node tools/load/summarize-sprint2-mixed.mjs <directorio de corrida>');
  console.log(JSON.stringify(await analyzeRun(process.argv[2]), null, 2));
}
