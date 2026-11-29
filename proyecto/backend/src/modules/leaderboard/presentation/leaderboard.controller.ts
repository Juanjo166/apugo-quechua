import {
  BadRequestException, Body, Controller, Get, Header, HttpCode, Inject, NotFoundException, Optional, Post, Query, Req, UseGuards,
} from '@nestjs/common';
import { FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import type { AuthenticatedRequest } from '../../identity/presentation/firebase-auth.guard.js';
import { GetLeaderboard } from '../application/leaderboard.js';
import { SaveRankingProfile } from '../application/ranking-profile.js';

@Controller('api/v1/leaderboard')
@UseGuards(FirebaseAuthGuard)
export class LeaderboardController {
  constructor(@Inject(GetLeaderboard) private readonly leaderboard: GetLeaderboard,
    @Optional() @Inject(SaveRankingProfile) private readonly profiles?: SaveRankingProfile) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  async top(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    if (Object.keys(query).some(key => key !== 'period' && key !== 'limit')) throw new BadRequestException();
    const period = query.period === undefined ? 'weekly' : query.period;
    const limit = query.limit === undefined ? '20' : query.limit;
    if ((period !== 'all' && period !== 'weekly') || typeof limit !== 'string' || !/^(?:[1-9]|[1-4][0-9]|50)$/.test(limit)) {
      throw new BadRequestException();
    }
    return { data: await this.leaderboard.execute(req.identity!.uid, period, Number(limit)) };
  }

  @Post('profile')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  async saveProfile(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Body() body: unknown) {
    const record = body !== null && typeof body === 'object' && Object.getPrototypeOf(body) === Object.prototype
      ? body as Record<string, unknown> : null;
    if (!this.profiles) throw new NotFoundException();
    if (Object.keys(query).length || !record || Object.keys(record).length !== 1 || !Object.hasOwn(record, 'displayName')) {
      throw new BadRequestException();
    }
    return { data: await this.profiles.execute(req.identity!.uid, record.displayName) };
  }
}
