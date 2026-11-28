import { BadRequestException, Controller, Get, Header, Inject, Query } from '@nestjs/common';
import { GetLessonCatalog } from '../application/lesson-catalog.js';

@Controller('api/v1/catalog')
export class LessonCatalogController {
  constructor(@Inject(GetLessonCatalog) private readonly catalog: GetLessonCatalog) {}

  @Get('lessons')
  @Header('Cache-Control', 'no-store')
  async list(@Query() query: Record<string, unknown>) {
    if (Object.keys(query).length) throw new BadRequestException();
    return { data: await this.catalog.execute() };
  }
}
