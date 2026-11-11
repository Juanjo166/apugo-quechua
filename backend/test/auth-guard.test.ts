import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { request as httpRequest } from 'node:http';
import { AddressInfo } from 'node:net';
import { Controller, Get, Module, Req, UseGuards } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { FirebaseAuthGuard, AuthenticatedRequest } from '../src/modules/identity/presentation/firebase-auth.guard.js';
import { IDENTITY_VERIFIER, IdentityUnavailable, InvalidIdentityToken } from '../src/modules/identity/application/ports/identity-verifier.js';
import { ApiErrorFilter } from '../src/infrastructure/api-error.filter.js';

// Ruta exclusiva de pruebas; no se publica en el backend.
@Controller('probe')
@UseGuards(FirebaseAuthGuard)
class ProbeController {
  @Get()
  run(@Req() request: AuthenticatedRequest) { return { uid: request.identity?.uid }; }
}

@Module({})
class TestModule {}

test('HTTP del guard: Bearer obligatorio, identidad verificada y errores sin secretos', async () => {
  let calls = 0;
  const app = await NestFactory.create({ module: TestModule, controllers: [ProbeController], providers: [
    FirebaseAuthGuard,
    { provide: IDENTITY_VERIFIER, useValue: { verify: async (token: string) => {
      calls++;
      if (token === 'invalid') throw new InvalidIdentityToken();
      if (token === 'offline') throw new IdentityUnavailable();
      if (token === 'unexpected') throw new Error('private-secret');
      return { uid: 'verified-user' };
    } } },
  ] }, { logger: false });
  app.useGlobalFilters(new ApiErrorFilter());
  try {
    await app.listen(0, '127.0.0.1');
    const port = (app.getHttpServer().address() as AddressInfo).port;
    const url = `http://127.0.0.1:${port}/probe`;
    for (const [authorization, status, code] of [
      [undefined, 401, 'missing_token'], ['Basic secret', 401, 'invalid_token'],
      ['Bearer x y', 401, 'invalid_token'], ['Bearer invalid', 401, 'invalid_token'],
      ['Bearer offline', 503, 'identity_unavailable'], ['Bearer unexpected', 503, 'identity_unavailable'],
    ] as const) {
      const response = await fetch(url, { headers: authorization ? { Authorization: authorization } : {} });
      assert.equal(response.status, status);
      const body = await response.json() as { error: { code: string; requestId: string } };
      assert.equal(body.error.code, code);
      assert.equal(response.headers.get('cache-control'), 'no-store');
      assert.equal(response.headers.get('x-request-id'), body.error.requestId);
      assert.equal(JSON.stringify(body).includes('private-secret'), false);
    }
    assert.equal(calls, 3);
    const success = await fetch(url, { headers: { Authorization: 'bearer valid' } });
    assert.equal(success.status, 200);
    assert.deepEqual(await success.json(), { uid: 'verified-user' });
    const duplicate = await new Promise<number>(resolve => {
      const req = httpRequest({ hostname: '127.0.0.1', port, path: '/probe', headers: ['Host', `127.0.0.1:${port}`, 'Authorization', 'Bearer valid', 'Authorization', 'Bearer other'] }, res => {
        res.resume(); resolve(res.statusCode!);
      });
      req.end();
    });
    assert.equal(duplicate, 401);
    assert.equal(calls, 4);
  } finally {
    await app.close();
  }
});
