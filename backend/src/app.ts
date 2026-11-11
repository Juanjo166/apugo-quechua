import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule, AppOverrides } from './app.module.js';
import { AppConfig } from './infrastructure/config.js';
import { DatabaseService } from './infrastructure/database.service.js';
import { ApiErrorFilter } from './infrastructure/api-error.filter.js';

export async function createApp(config: AppConfig, database?: Pick<DatabaseService, 'isReady'>, overrides: AppOverrides = {}) {
  const app = await NestFactory.create(AppModule.register(config, database, overrides), { logger: false });
  app.enableCors({
    origin: config.allowedOrigins,
    methods: ['GET', 'POST', 'OPTIONS'],
    allowedHeaders: ['Authorization', 'Content-Type'],
  });
  app.enableShutdownHooks();
  app.useGlobalFilters(new ApiErrorFilter());
  return app;
}
