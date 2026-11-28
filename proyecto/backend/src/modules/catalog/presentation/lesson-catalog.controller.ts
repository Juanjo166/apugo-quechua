import { BadRequestException, Controller, Get, Header, Inject, Query, Res } from '@nestjs/common';
import { InMemoryLessonCatalog } from '../infrastructure/in-memory-lesson-catalog.js';

@Controller('api/v1/catalog')
export class LessonCatalogController {
  constructor(@Inject(InMemoryLessonCatalog) private readonly catalog: InMemoryLessonCatalog) {}

  @Get('lessons')
  @Header('Cache-Control', 'no-store')
  async list(@Query() query: Record<string, unknown>,
    @Res({ passthrough: true }) response: { setHeader(name: string, value: string): unknown }) {
    if (Object.keys(query).length) throw new BadRequestException();
    const { lessons, status } = await this.catalog.read();
    response.setHeader('X-Catalog-Cache', status);
    return { data: lessons };
  }
}
