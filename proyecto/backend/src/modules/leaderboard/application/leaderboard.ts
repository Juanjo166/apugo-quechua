import type { GetCurrentAccount } from '../../identity/application/accounts.js';
import { activityWeekKey } from '../../lesson-completion/domain/lesson-activity-calendar.js';

export type LeaderboardPeriod = 'weekly' | 'all';
export interface LeaderboardEntry {
  readonly rankingId: string;
  readonly displayName: string;
  readonly xp: string;
  readonly streak: number;
  readonly isMe: boolean;
}
export interface LeaderboardRepository {
  top(viewerId: string, weekStart: string | null, limit: number): Promise<readonly LeaderboardEntry[]>;
}
export class LeaderboardStorageUnavailable extends Error {}

export class GetLeaderboard {
  constructor(private readonly account: GetCurrentAccount, private readonly repository: LeaderboardRepository,
    private readonly clock: () => Date = () => new Date()) {}

  async execute(verifiedUid: string, period: LeaderboardPeriod, limit: number) {
    const viewer = await this.account.execute(verifiedUid);
    const weekStart = period === 'weekly' ? activityWeekKey(this.clock()) : null;
    const rows = await this.repository.top(viewer.id, weekStart, limit);
    const entries = rows.map(({ rankingId, displayName, xp, streak, isMe }, index) => ({
      position: index + 1, rankingId, displayName, xp, streak, isMe,
    }));
    return { period, weekStart, entries };
  }
}
