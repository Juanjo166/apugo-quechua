import { Body, Controller, Get, Header, HttpCode, Inject, Param, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import { AuthenticatedRequest, FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import { contentId, readContentAction, readDraft } from '../application/content.js';
import { PostgresContent } from '../infrastructure/postgres-content.js';
import { cursor } from './pilot-query.js';

@Controller('api/v1/teaching-pilot/teacher/content')
@UseGuards(FirebaseAuthGuard)
export class TeachingContentController {
  constructor(@Inject(PostgresContent) private readonly content: PostgresContent) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  list(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    return this.content.list(req.identity!.uid, cursor(query));
  }

  @Post()
  @Header('Cache-Control', 'no-store')
  async create(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.content.create(req.identity!.uid, readDraft(body, true)) };
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  async get(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string) {
    cursor(query, false);
    return { data: await this.content.get(req.identity!.uid, contentId(id)) };
  }

  @Put(':id')
  @Header('Cache-Control', 'no-store')
  async replace(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.content.replace(req.identity!.uid, contentId(id), readDraft(body, false)) };
  }

  @Post(':id/state')
  @Header('Cache-Control', 'no-store')
  @HttpCode(200)
  async state(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string, @Body() body: unknown) {
    cursor(query, false);
    const { version, action } = readContentAction(body);
    return { data: await this.content.changeState(req.identity!.uid, contentId(id), version, action) };
  }
}
