import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule, AppOverrides } from './app.module.js';
import { AppConfig } from './infrastructure/config.js';
import { DatabaseService } from './infrastructure/database.service.js';
import { ApiErrorFilter } from './infrastructure/api-error.filter.js';
import { mountSwaggerUi } from './infrastructure/swagger-ui.js';

export async function createApp(config: AppConfig, database?: Pick<DatabaseService, 'isReady'>, overrides: AppOverrides = {}) {
  const app = await NestFactory.create<NestExpressApplication>(AppModule.register(config, database, overrides), { logger: false });
  if (config.teachingPilot) app.useBodyParser('json', { limit: '64kb' });
  app.enableCors({
    origin: config.allowedOrigins,
    methods: config.teachingPilot ? ['GET', 'POST', 'PUT', 'PATCH', 'OPTIONS'] : ['GET', 'POST', 'OPTIONS'],
    allowedHeaders: ['Authorization', 'Content-Type'],
  });
  app.enableShutdownHooks();
  app.useGlobalFilters(new ApiErrorFilter());
  if (config.swaggerUi) mountSwaggerUi(app);
  return app;
}
