import { readFileSync } from 'node:fs';
import { Controller, Get, Header } from '@nestjs/common';

// Contrato versionado, empaquetado junto al backend. Nunca deriva de secretos.
const contract: object = JSON.parse(readFileSync('openapi.json', 'utf8'));

@Controller()
export class OpenApiController {
  @Get('openapi.json')
  @Header('Cache-Control', 'no-store')
  document(): object {
    return contract;
  }
}
