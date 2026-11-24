import { BadRequestException, Controller, Get, Header, Inject, Query, Req, UseGuards } from '@nestjs/common';
import { FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import type { AuthenticatedRequest } from '../../identity/presentation/firebase-auth.guard.js';
import { GetLessonProgress } from '../application/get-lesson-progress.js';

@Controller('api/v1/progress')
@UseGuards(FirebaseAuthGuard)
export class LessonProgressController {
  constructor(@Inject(GetLessonProgress) private readonly progress: GetLessonProgress) {}

  @Get('lessons')
  @Header('Cache-Control', 'no-store')
  async list(@Req() request: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    if (Object.keys(query).length) throw new BadRequestException();
    return { data: await this.progress.execute(request.identity!.uid) };
  }
}
