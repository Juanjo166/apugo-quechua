import { Body, Controller, Get, Header, Inject, Param, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import { AuthenticatedRequest, FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import { contentId } from '../application/content.js';
import { readAnswers, readAssignment } from '../application/evaluations.js';
import { PostgresEvaluations } from '../infrastructure/postgres-evaluations.js';
import { cursor } from './pilot-query.js';

@Controller('api/v1/teaching-pilot')
@UseGuards(FirebaseAuthGuard)
export class TeachingEvaluationsController {
  constructor(@Inject(PostgresEvaluations) private readonly evaluations: PostgresEvaluations) {}

  @Post('teacher/assignments')
  @Header('Cache-Control', 'no-store')
  async assign(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Body() body: unknown) {
    cursor(query, false);
    const { groupId, revisionId } = readAssignment(body);
    return { data: await this.evaluations.assign(req.identity!.uid, groupId, revisionId) };
  }

  @Get('teacher/groups/:id/report')
  @Header('Cache-Control', 'no-store')
  report(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string) {
    return this.evaluations.report(req.identity!.uid, contentId(id), cursor(query));
  }

  @Get('student/assignments')
  @Header('Cache-Control', 'no-store')
  list(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    return this.evaluations.list(req.identity!.uid, cursor(query));
  }

  @Get('student/assignments/:id')
  @Header('Cache-Control', 'no-store')
  async get(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string) {
    cursor(query, false);
    return { data: await this.evaluations.get(req.identity!.uid, contentId(id)) };
  }

  @Get('student/assignments/:id/submission')
  @Header('Cache-Control', 'no-store')
  async result(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string) {
    cursor(query, false);
    return { data: await this.evaluations.result(req.identity!.uid, contentId(id)) };
  }

  @Put('student/assignments/:id/submission')
  @Header('Cache-Control', 'no-store')
  async submit(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.evaluations.submit(req.identity!.uid, contentId(id), readAnswers(body)) };
  }
}
