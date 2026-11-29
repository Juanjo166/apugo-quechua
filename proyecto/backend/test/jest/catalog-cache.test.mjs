import { expect, jest, test } from '@jest/globals';
import { CatalogUnavailable, GetLessonCatalog } from '../../dist/modules/catalog/application/lesson-catalog.js';
import { COURSE_LESSON_COUNT, expectedUnit } from '../../dist/modules/catalog/domain/lesson.js';
import { InMemoryLessonCatalog, LESSON_CATALOG_TTL_MS } from '../../dist/modules/catalog/infrastructure/in-memory-lesson-catalog.js';

const lessons = Array.from({ length: COURSE_LESSON_COUNT }, (_, index) => ({
  id: index + 1, unit: expectedUnit(index + 1), title: 'Leccion', subtitle: 'Subtitulo',
}));

test('reutiliza el catalogo vigente y refresca al vencer el TTL', async () => {
  let time = 0;
  const list = jest.fn().mockResolvedValue(lessons);
  const cache = new InMemoryLessonCatalog(new GetLessonCatalog({ list }), () => time);
  expect(await cache.read()).toEqual({ lessons, status: 'MISS' });
  time = LESSON_CATALOG_TTL_MS - 1;
  expect(await cache.read()).toEqual({ lessons, status: 'HIT' });
  expect(list).toHaveBeenCalledTimes(1);
  time++;
  expect(await cache.read()).toEqual({ lessons, status: 'MISS' });
  expect(list).toHaveBeenCalledTimes(2);
});

test('las consultas simultaneas comparten una carga y no se guarda un catalogo incompleto', async () => {
  let finish;
  const list = jest.fn().mockImplementationOnce(() => new Promise(resolve => { finish = resolve; }))
    .mockResolvedValue(lessons);
  const cache = new InMemoryLessonCatalog(new GetLessonCatalog({ list }));
  const first = cache.read();
  const second = cache.read();
  expect(list).toHaveBeenCalledTimes(1);
  finish(lessons.slice(0, -1));
  await expect(first).rejects.toBeInstanceOf(CatalogUnavailable);
  await expect(second).rejects.toBeInstanceOf(CatalogUnavailable);
  expect(await cache.read()).toEqual({ lessons, status: 'MISS' });
  expect(await cache.read()).toEqual({ lessons, status: 'HIT' });
  expect(list).toHaveBeenCalledTimes(2);
});

test('nivel 2: comparte el catalogo entre instancias via Redis y revalida su contenido', async () => {
  const { MemorySharedCache } = await import('../../dist/infrastructure/shared-cache.js');
  const { LESSON_CATALOG_SHARED_KEY } = await import('../../dist/modules/catalog/infrastructure/in-memory-lesson-catalog.js');
  const shared = new MemorySharedCache();
  const list = jest.fn().mockResolvedValue(lessons);
  const first = new InMemoryLessonCatalog(new GetLessonCatalog({ list }), () => 0, shared);
  const second = new InMemoryLessonCatalog(new GetLessonCatalog({ list }), () => 0, shared);
  expect(await first.read()).toEqual({ lessons, status: 'MISS' });
  // Otra instancia no consulta PostgreSQL: lo toma de Redis y luego de su memoria.
  expect(await second.read()).toEqual({ lessons, status: 'REDIS' });
  expect(await second.read()).toEqual({ lessons, status: 'HIT' });
  expect(list).toHaveBeenCalledTimes(1);

  // Contenido corrupto o incompleto en Redis se ignora y se recarga.
  await shared.set(LESSON_CATALOG_SHARED_KEY, JSON.stringify(lessons.slice(1)), 60_000);
  const third = new InMemoryLessonCatalog(new GetLessonCatalog({ list }), () => 0, shared);
  expect(await third.read()).toEqual({ lessons, status: 'MISS' });
  await shared.set(LESSON_CATALOG_SHARED_KEY, '{no-json', 60_000);
  const fourth = new InMemoryLessonCatalog(new GetLessonCatalog({ list }), () => 0, shared);
  expect(await fourth.read()).toEqual({ lessons, status: 'MISS' });

  // Si Redis falla, la API sigue con PostgreSQL.
  shared.failing = true;
  const fifth = new InMemoryLessonCatalog(new GetLessonCatalog({ list }), () => 0, shared);
  expect(await fifth.read()).toEqual({ lessons, status: 'MISS' });
});
