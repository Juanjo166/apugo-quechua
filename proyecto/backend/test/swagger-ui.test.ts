import { strict as assert } from 'node:assert';
import { test } from 'node:test';
import { createApp } from '../src/app.js';

test('Swagger UI carga el contrato local solo cuando se habilita', async () => {
  for (const swaggerUi of [false, true]) {
    const app = await createApp({
      port: 3000, databaseUrl: 'postgresql://unused/unused',
      allowedOrigins: [], firebaseProjectId: 'apugo-test', swaggerUi,
    }, { isReady: async () => true });
    try {
      await app.listen(0, '127.0.0.1');
      const base = await app.getUrl();
      const contract = await fetch(`${base}/openapi.json`);
      assert.equal(contract.status, 200);
      assert.equal((await contract.json()).info.title, 'ApuGO API');
      const page = await fetch(`${base}/api/docs`);
      assert.equal(page.status, swaggerUi ? 200 : 404);
      if (!swaggerUi) {
        await page.body?.cancel();
        continue;
      }
      assert.match(page.headers.get('content-type') ?? '', /^text\/html/);
      assert.match(page.headers.get('content-security-policy') ?? '', /connect-src 'self'/);
      const html = await page.text();
      assert.match(html, /ApuGO API \| Swagger UI/);
      assert.match(html, /\/api\/docs\/swagger-ui-bundle\.js/);
      for (const [asset, type] of [['swagger-ui.css', 'text/css'], ['swagger-ui-bundle.js', 'text/javascript']]) {
        const response = await fetch(`${base}/api/docs/${asset}`);
        assert.equal(response.status, 200);
        assert.ok(response.headers.get('content-type')?.startsWith(type));
        assert.ok((await response.arrayBuffer()).byteLength > 1000);
      }
      const initializer = await fetch(`${base}/api/docs/init.js`);
      assert.equal(initializer.status, 200);
      const script = await initializer.text();
      assert.match(script, /url: '\/openapi\.json'/);
      assert.match(script, /supportedSubmitMethods: \['get'\]/);
      assert.match(script, /persistAuthorization: false/);
    } finally {
      await app.close();
    }
  }
});
