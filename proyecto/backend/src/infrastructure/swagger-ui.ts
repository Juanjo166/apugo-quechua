import { readFileSync } from 'node:fs';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { createRequire } from 'node:module';
import type { NestExpressApplication } from '@nestjs/platform-express';

const page = `<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>ApuGO API | Swagger UI</title>
  <link rel="stylesheet" href="/api/docs/swagger-ui.css">
  <script defer src="/api/docs/swagger-ui-bundle.js"></script>
  <script defer src="/api/docs/init.js"></script>
</head>
<body>
  <div id="swagger-ui"></div>
  <noscript>Activa JavaScript para explorar el contrato OpenAPI.</noscript>
</body>
</html>`;

const initializer = `SwaggerUIBundle({
  url: '/openapi.json',
  dom_id: '#swagger-ui',
  deepLinking: true,
  filter: true,
  displayRequestDuration: true,
  supportedSubmitMethods: ['get'],
  validatorUrl: null,
  persistAuthorization: false,
  queryConfigEnabled: false
});`;

export function mountSwaggerUi(app: NestExpressApplication): void {
  const require = createRequire(import.meta.url);
  const router = app.getHttpAdapter();
  const serve = (route: string, type: string, body: string | Buffer) => {
    router.get(route, (_request: IncomingMessage, response: ServerResponse) => {
      response.setHeader('Content-Type', type);
      response.setHeader('Cache-Control', 'no-store');
      response.setHeader('X-Content-Type-Options', 'nosniff');
      response.setHeader('Content-Security-Policy', "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'");
      response.end(body);
    });
  };

  serve('/api/docs', 'text/html; charset=utf-8', page);
  serve('/api/docs/init.js', 'text/javascript; charset=utf-8', initializer);
  for (const [file, type] of [['swagger-ui.css', 'text/css'], ['swagger-ui-bundle.js', 'text/javascript']]) {
    serve(`/api/docs/${file}`, `${type}; charset=utf-8`, readFileSync(require.resolve(`swagger-ui-dist/${file}`)));
  }
}
