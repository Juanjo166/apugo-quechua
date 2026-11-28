// Visor local de los contratos OpenAPI con Swagger UI. Sin dependencias.
// Uso desde la raiz: node tools/swagger/serve.mjs  ->  http://127.0.0.1:8090
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';

const root = fileURLToPath(new URL('../../', import.meta.url));
const port = Number(process.env.PORT ?? 8090);
const routes = {
  '/': [join(root, 'tools/swagger/index.html'), 'text/html; charset=utf-8'],
  '/contracts/general.json': [join(root, 'backend/openapi.json'), 'application/json'],
  '/contracts/docente.json': [join(root, 'backend/teaching-pilot.openapi.json'), 'application/json'],
};

createServer(async (req, res) => {
  const route = routes[new URL(req.url, 'http://localhost').pathname];
  if (!route || req.method !== 'GET') {
    res.writeHead(404).end();
    return;
  }
  try {
    res.writeHead(200, { 'Content-Type': route[1], 'Cache-Control': 'no-store' });
    res.end(await readFile(route[0]));
  } catch {
    res.writeHead(500).end();
  }
}).listen(port, '127.0.0.1', () => {
  console.log(`Swagger UI de ApuGO en http://127.0.0.1:${port}`);
});
