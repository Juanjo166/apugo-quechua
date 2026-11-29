import {
  BadRequestException, Body, Controller, Header, HttpCode, Inject, Param, Post, Query, Req, UseGuards,
} from '@nestjs/common';
import { FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import type { AuthenticatedRequest } from '../../identity/presentation/firebase-auth.guard.js';
import { LessonAttempts } from '../application/lesson-attempts.js';

interface TrialRequest extends AuthenticatedRequest {
  headers: AuthenticatedRequest['headers'] & { 'content-length'?: string; 'transfer-encoding'?: string };
}

function inputRecord(body: unknown): Record<string, unknown> | null {
  return body !== null && typeof body === 'object' && Object.getPrototypeOf(body) === Object.prototype
    ? body as Record<string, unknown> : null;
}

@Controller('api/v1')
@UseGuards(FirebaseAuthGuard)
export class LessonAttemptsController {
  constructor(@Inject(LessonAttempts) private readonly attempts: LessonAttempts) {}

  @Post('lessons/:lessonId/attempts')
  @Header('Cache-Control', 'no-store')
  async start(@Req() request: TrialRequest, @Query() query: Record<string, unknown>,
    @Param('lessonId') lessonId: string, @Body() body: unknown) {
    const record = inputRecord(body);
    const hasBody = Number(request.headers['content-length'] ?? 0) > 0 || request.headers['transfer-encoding'];
    const id = Number(lessonId);
    if (Object.keys(query).length || !Number.isSafeInteger(id) || id < 1 || String(id) !== lessonId ||
      (body === undefined ? hasBody : !record || Object.keys(record).length > 0)) throw new BadRequestException();
    return { data: await this.attempts.start(request.identity!.uid, id) };
  }

  @Post('lesson-attempts/:attemptId/complete')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  async complete(@Req() request: TrialRequest, @Query() query: Record<string, unknown>,
    @Param('attemptId') attemptId: string, @Body() body: unknown) {
    const record = inputRecord(body);
    const field = this.attempts.submissionField;
    if (Object.keys(query).length || !record || Object.keys(record).length !== 1 || !Object.hasOwn(record, field)) {
      throw new BadRequestException();
    }
    return { data: await this.attempts.complete(request.identity!.uid, attemptId, record[field]) };
  }
}
