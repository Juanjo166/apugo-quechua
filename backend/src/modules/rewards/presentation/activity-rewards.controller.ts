import { BadRequestException, Body, Controller, Header, HttpCode, Inject, Param, Post, Query, Req, UseGuards } from '@nestjs/common';
import { FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import type { AuthenticatedRequest } from '../../identity/presentation/firebase-auth.guard.js';
import { ActivityRewards } from '../application/activity-rewards.js';
import type { ActivityKind } from '../application/activity-rewards.js';

interface RewardRequest extends AuthenticatedRequest {
  headers: AuthenticatedRequest['headers'] & { 'content-length'?: string; 'transfer-encoding'?: string };
}

function fields(request: RewardRequest, query: object, body: unknown): Record<string, unknown> {
  if (Object.keys(query).length) throw new BadRequestException();
  if (body === undefined && !request.headers['transfer-encoding'] && !Number(request.headers['content-length'] ?? 0)) return {};
  if (!body || typeof body !== 'object' || Object.getPrototypeOf(body) !== Object.prototype) throw new BadRequestException();
  return body as Record<string, unknown>;
}

@Controller('api/v1')
@UseGuards(FirebaseAuthGuard)
export class ActivityRewardsController {
  constructor(@Inject(ActivityRewards) private readonly rewards: ActivityRewards) {}

  @Post('practice-attempts')
  @Header('Cache-Control', 'no-store')
  async startPractice(@Req() req: RewardRequest, @Query() query: object, @Body() body: unknown) {
    const input = fields(req, query, body);
    const mode = input.mode;
    if (Object.keys(input).length !== 1 || !Object.hasOwn(input, 'mode') ||
      (mode !== 'mistakes' && mode !== 'review' && mode !== 'timed')) throw new BadRequestException();
    return { data: await this.rewards.start(req.identity!.uid, { kind: 'practice', mode }) };
  }

  @Post('dialogues/:dialogueId/attempts')
  @Header('Cache-Control', 'no-store')
  async startDialogue(@Req() req: RewardRequest, @Query() query: object, @Body() body: unknown, @Param('dialogueId') id: string) {
    const dialogueId = Number(id);
    if (Object.keys(fields(req, query, body)).length || !Number.isSafeInteger(dialogueId) || dialogueId < 1 || String(dialogueId) !== id) {
      throw new BadRequestException();
    }
    return { data: await this.rewards.start(req.identity!.uid, { kind: 'dialogue', dialogueId }) };
  }

  @Post('practice-attempts/:attemptId/answers')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  async answer(@Req() req: RewardRequest, @Query() query: object, @Body() body: unknown, @Param('attemptId') id: string) {
    const input = fields(req, query, body);
    if (Object.keys(input).length !== 3 || typeof input.sequence !== 'number' ||
      !['sequence', 'exerciseId', 'optionId'].every(key => Object.hasOwn(input, key))) throw new BadRequestException();
    return { data: await this.rewards.answerTimed(req.identity!.uid, id, input.sequence,
      { exerciseId: input.exerciseId, optionId: input.optionId }) };
  }

  @Post('practice-attempts/:attemptId/complete')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  finishPractice(@Req() req: RewardRequest, @Query() query: object, @Body() body: unknown, @Param('attemptId') id: string) {
    return this.finish(req, query, body, id, 'practice');
  }

  @Post('dialogue-attempts/:attemptId/complete')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  finishDialogue(@Req() req: RewardRequest, @Query() query: object, @Body() body: unknown, @Param('attemptId') id: string) {
    return this.finish(req, query, body, id, 'dialogue');
  }

  private async finish(req: RewardRequest, query: object, body: unknown, id: string, kind: ActivityKind) {
    const input = fields(req, query, body);
    const keys = Object.keys(input);
    if (keys.length && (keys.length !== 1 || !Object.hasOwn(input, 'answers') || !Array.isArray(input.answers))) {
      throw new BadRequestException();
    }
    return { data: await this.rewards.complete(req.identity!.uid, kind, id, input.answers) };
  }
}
