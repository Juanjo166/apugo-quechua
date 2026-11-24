import { BadRequestException, Controller, Get, Header, Inject, Query, Req, UseGuards } from '@nestjs/common';
import { FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import type { AuthenticatedRequest } from '../../identity/presentation/firebase-auth.guard.js';
import { GetLeaderboard } from '../application/leaderboard.js';

@Controller('api/v1/leaderboard')
@UseGuards(FirebaseAuthGuard)
export class LeaderboardController {
  constructor(@Inject(GetLeaderboard) private readonly leaderboard: GetLeaderboard) {}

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
}
