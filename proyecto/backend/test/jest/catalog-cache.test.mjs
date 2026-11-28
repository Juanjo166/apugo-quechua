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
