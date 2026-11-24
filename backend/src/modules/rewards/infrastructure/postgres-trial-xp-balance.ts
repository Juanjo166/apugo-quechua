import type { PoolClient } from 'pg';

export interface TrialXpCredit {
  readonly xpEarned: number;
  readonly weekKey: string;
  readonly confirmedAt: Date;
  readonly streak?: number;
  readonly crownsEarned?: number;
  readonly perfectLessonsEarned?: number;
}

type TrialXpBalanceLock = { kind: 'locked'; balance: PostgresTrialXpBalance } |
  { kind: 'profile_not_initialized' | 'account_inactive' | 'trial_disabled' };

export class PostgresTrialXpBalance {
  private constructor(private readonly sql: PoolClient, readonly userId: string,
    readonly streak: number, readonly lastActivityAt: Date | null) {}

  // Debe ejecutarse en la transaccion del caso de uso, antes de bloquear el intento.
  static async lock(sql: PoolClient, verifiedUid: string): Promise<TrialXpBalanceLock> {
    const { rows: [user] } = await sql.query<{ id: string; status: string }>(
      'SELECT id, status FROM app_users WHERE firebase_uid = $1 FOR UPDATE', [verifiedUid],
    );
    if (!user) return { kind: 'profile_not_initialized' };
    if (user.status !== 'active') return { kind: 'account_inactive' };
    const { rows: [account] } = await sql.query<{ streak: number; lastActivityAt: Date | null }>(`
      SELECT streak, last_activity_at AS "lastActivityAt" FROM lesson_completion_accounts WHERE user_id = $1 FOR UPDATE`, [user.id]);
    if (!account) return { kind: 'trial_disabled' };
    return { kind: 'locked', balance: new PostgresTrialXpBalance(sql, user.id, account.streak, account.lastActivityAt) };
  }

  async credit(write: TrialXpCredit): Promise<void> {
    const { rowCount } = await this.sql.query(`UPDATE lesson_completion_accounts SET total_xp = total_xp + $2,
      weekly_xp = (CASE WHEN weekly_xp_week = $3 THEN weekly_xp ELSE 0 END) + $2, weekly_xp_week = $3,
      crowns = crowns + $4, streak = COALESCE($5, streak), perfect_lessons = perfect_lessons + $6,
      last_activity_at = $7 WHERE user_id = $1`, [this.userId, write.xpEarned, write.weekKey, write.crownsEarned ?? 0,
      write.streak ?? null, write.perfectLessonsEarned ?? 0, write.confirmedAt]);
    if (rowCount !== 1) throw new Error('No se actualizo el saldo del ensayo.');
  }
}
