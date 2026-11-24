import { Controller, Get, Header, Inject, ServiceUnavailableException } from '@nestjs/common';
import { DatabaseService } from '../../infrastructure/database.service.js';

@Controller('health')
export class HealthController {
  constructor(@Inject(DatabaseService) private readonly database: DatabaseService) {}

  @Get('live')
  @Header('Cache-Control', 'no-store')
  live(): { status: string } {
    return { status: 'ok' };
  }

  @Get('ready')
  @Header('Cache-Control', 'no-store')
  async ready(): Promise<{ status: string }> {
    if (!(await this.database.isReady())) {
      throw new ServiceUnavailableException('Servicio temporalmente no disponible.');
    }
    return { status: 'ok' };
  }
}
