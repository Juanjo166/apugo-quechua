import { expect, jest, test } from '@jest/globals';
import { MemorySharedCache } from '../../dist/infrastructure/shared-cache.js';
import { CachedLeaderboardRepository, LEADERBOARD_CACHE_KEY, LEADERBOARD_CACHE_TTL_MS, LEADERBOARD_REFRESH_MS }
  from '../../dist/modules/leaderboard/infrastructure/cached-leaderboard.repository.js';

const rows = [
  { userId: 'u-ana', rankingId: 'r-ana', displayName: 'Ana', xp: '320', streak: 3 },
  { userId: 'u-luis', rankingId: 'r-luis', displayName: 'Luis', xp: '160', streak: 1 },
];

function setup() {
  let time = 0;
  const cache = new MemorySharedCache(() => time);
  const source = { rows: jest.fn().mockImplementation(async () => rows) };
  const repository = new CachedLeaderboardRepository(source, cache);
  return { cache, source, repository, advance: ms => { time += ms; } };
}

test('cachea filas independientes del lector y calcula isMe sin exponer el ID interno', async () => {
  const { source, repository } = setup();
  const ana = await repository.top('u-ana', null, 20);
  const luis = await repository.top('u-luis', null, 20);
  expect(source.rows).toHaveBeenCalledTimes(1);
  expect(ana.map(e => [e.displayName, e.isMe])).toEqual([['Ana', true], ['Luis', false]]);
  expect(luis.map(e => e.isMe)).toEqual([false, true]);
  expect(JSON.stringify(ana)).not.toContain('u-ana');
});

test('separa periodos y limites, vence con el TTL y se renueva un segundo despues de escribir', async () => {
  const { source, repository, advance } = setup();
  await repository.top('u-ana', null, 20);
  await repository.top('u-ana', '2026-11-23', 20);
  await repository.top('u-ana', null, 50);
  expect(source.rows).toHaveBeenCalledTimes(3);
  await repository.top('u-ana', null, 20);
  expect(source.rows).toHaveBeenCalledTimes(3);
  advance(LEADERBOARD_CACHE_TTL_MS);
  await repository.top('u-ana', null, 20);
  expect(source.rows).toHaveBeenCalledTimes(4);
  await repository.invalidate();
  advance(LEADERBOARD_REFRESH_MS - 1);
  await repository.invalidate(); // Otra escritura no alarga la espera.
  await repository.top('u-ana', null, 20);
  expect(source.rows).toHaveBeenCalledTimes(4);
  advance(1);
  await repository.top('u-ana', null, 20);
  expect(source.rows).toHaveBeenCalledTimes(5);
});

test('las lecturas simultaneas comparten una consulta y un fallo no queda guardado', async () => {
  const { source, repository } = setup();
  await Promise.all([repository.top('u-ana', null, 20), repository.top('u-luis', null, 20)]);
  expect(source.rows).toHaveBeenCalledTimes(1);
  source.rows.mockRejectedValueOnce(new Error('sin base'));
  await expect(repository.top('u-ana', null, 50)).rejects.toThrow('sin base');
  expect(await repository.top('u-ana', null, 50)).toHaveLength(2);
});

test('ignora contenido invalido y funciona sin Redis', async () => {
  const { cache, source, repository } = setup();
  await cache.hashSet(LEADERBOARD_CACHE_KEY, 'all:20', JSON.stringify([{ rankingId: 'x' }]), 60_000);
  expect(await repository.top('u-ana', null, 20)).toHaveLength(2);
  expect(source.rows).toHaveBeenCalledTimes(1);
  cache.failing = true;
  expect(await repository.top('u-ana', null, 20)).toHaveLength(2);
  expect(source.rows).toHaveBeenCalledTimes(2);
});
