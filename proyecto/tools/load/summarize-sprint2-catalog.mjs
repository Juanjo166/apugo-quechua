import { createReadStream } from 'node:fs';
import { pipeline } from 'node:stream/promises';
import { createGunzip } from 'node:zlib';

const stages = new Map([200, 300, 500, 1000, 1500, 2000].map((vus, index) =>
  [String(index * 2 + 1), { targetVus: vus, durations: [], invalid: 0, checks: 0,
    firstCheckMs: Infinity, lastCheckMs: -Infinity }]));

function percentile(sorted, p) {
  const index = (sorted.length - 1) * p;
  const lower = Math.floor(index);
  return sorted[lower] + (sorted[Math.ceil(index)] - sorted[lower]) * (index - lower);
}

async function summarize(path) {
  let maximumVus = 0;
  const input = createReadStream(path, { encoding: path.endsWith('.gz') ? undefined : 'utf8' });
  const streams = path.endsWith('.gz') ? [input, createGunzip().setEncoding('utf8')] : [input];
  await pipeline(...streams, async source => {
    let remaining = '';
    function consume(line) {
      if (!line.trim()) return;
      const { type, metric, data } = JSON.parse(line);
      if (type !== 'Point') return;
      if (metric === 'vus') maximumVus = Math.max(maximumVus, data.value);
      const stage = stages.get(data.tags?.stage);
      if (!stage || data.tags.scenario !== 'catalog') return;
      if (metric === 'http_req_duration') stage.durations.push(data.value);
      if (metric === 'catalog_invalid') {
        stage.checks++;
        stage.invalid += data.value;
        const observed = Date.parse(data.time);
        if (Number.isFinite(observed)) {
          stage.firstCheckMs = Math.min(stage.firstCheckMs, observed);
          stage.lastCheckMs = Math.max(stage.lastCheckMs, observed);
        }
      }
    }
    for await (const chunk of source) {
      const lines = (remaining + chunk).split('\n');
      remaining = lines.pop();
      for (const line of lines) consume(line);
    }
    consume(remaining);
  });
  return {
    maximumVus,
    plateaus: [...stages.values()].map(({ targetVus, durations, invalid, checks, firstCheckMs, lastCheckMs }) => {
      durations.sort((a, b) => a - b);
      return {
        targetVus, requests: durations.length, checks, invalid,
        observedSeconds: Number.isFinite(firstCheckMs) ? (lastCheckMs - firstCheckMs) / 1000 : null,
        invalidPercent: checks ? invalid * 100 / checks : null,
        p95Ms: durations.length ? percentile(durations, 0.95) : null,
        p99Ms: durations.length ? percentile(durations, 0.99) : null,
      };
    }),
  };
}

const path = process.argv[2];
if (!path) {
  console.error('Uso: node tools/load/summarize-sprint2-catalog.mjs <serie.json[.gz]>');
  process.exitCode = 1;
} else {
  const summary = await summarize(path);
  console.info(JSON.stringify(summary, null, 2));
}
