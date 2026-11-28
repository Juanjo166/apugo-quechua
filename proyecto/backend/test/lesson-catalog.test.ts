import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CatalogUnavailable, GetLessonCatalog } from '../src/modules/catalog/application/lesson-catalog.js';

test('el caso de uso no entrega catalogos desordenados o incompatibles', async () => {
  const lessons = Array.from({ length: 30 }, (_, i) => ({
    id: i + 1, unit: i < 12 ? 1 : i < 20 ? 2 : i < 28 ? 3 : 4,
    title: 'Leccion', subtitle: 'Prueba',
  }));
  for (const changes of [{ id: 2 }, { unit: 2 }, { title: ' \t' }, { subtitle: '' }]) {
    const incomplete = [{ ...lessons[0], ...changes }, ...lessons.slice(1)];
    const get = new GetLessonCatalog({ list: async () => incomplete });
    await assert.rejects(get.execute(), CatalogUnavailable);
  }
  const get = new GetLessonCatalog({ list: async () => lessons });
  assert.deepEqual(await get.execute(), lessons);
});
