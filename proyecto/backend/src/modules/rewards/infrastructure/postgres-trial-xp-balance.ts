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
  static async lock(sql: PoolClient, verifiedUid: string, options: { enroll?: boolean } = {}): Promise<TrialXpBalanceLock> {
    // Caso habitual (cuenta activa ya inscrita): un viaje. Bloquea primero al
    // usuario y luego su saldo, en el mismo orden que el camino completo.
    const { rows: [ready] } = await sql.query<{ id: string; streak: number; lastActivityAt: Date | null }>({
      name: 'xp-balance-lock', text: `SELECT u.id, a.streak, a.last_activity_at AS "lastActivityAt"
        FROM app_users u JOIN lesson_completion_accounts a ON a.user_id = u.id
        WHERE u.firebase_uid = $1 AND u.status = 'active' FOR UPDATE OF u, a`, values: [verifiedUid] });
    if (ready) {
      return { kind: 'locked', balance: new PostgresTrialXpBalance(sql, ready.id, ready.streak, ready.lastActivityAt) };
    }
    const { rows: [user] } = await sql.query<{ id: string; status: string }>(
      'SELECT id, status FROM app_users WHERE firebase_uid = $1 FOR UPDATE', [verifiedUid],
    );
    if (!user) return { kind: 'profile_not_initialized' };
    if (user.status !== 'active') return { kind: 'account_inactive' };
    if (options.enroll) await PostgresTrialXpBalance.enroll(sql, user.id);
    const { rows: [account] } = await sql.query<{ streak: number; lastActivityAt: Date | null }>(`
      SELECT streak, last_activity_at AS "lastActivityAt" FROM lesson_completion_accounts WHERE user_id = $1 FOR UPDATE`, [user.id]);
    if (!account) return { kind: 'trial_disabled' };
    return { kind: 'locked', balance: new PostgresTrialXpBalance(sql, user.id, account.streak, account.lastActivityAt) };
  }

  // En produccion (SDD-009) cada cuenta activa empieza con saldo cero; en los
  // ensayos la inscripcion sigue siendo explicita.
  static async enroll(sql: PoolClient, userId: string): Promise<void> {
    await sql.query(`INSERT INTO lesson_completion_accounts
      (user_id, source_updated_at, total_xp, weekly_xp, weekly_xp_week, crowns, streak, perfect_lessons, last_activity_at)
      VALUES ($1, now(), 0, 0, date_trunc('week', now() AT TIME ZONE 'America/Lima')::date, 0, 0, 0, NULL)
      ON CONFLICT (user_id) DO NOTHING`, [userId]);
  }

  /** `extra` antepone escrituras del caso de uso (clausula WITH, parametros desde $8). */
  async credit(write: TrialXpCredit, extra?: { name: string; sql: string; values: unknown[] }): Promise<void> {
    const { rowCount } = await this.sql.query({ ...(extra ? { name: extra.name } : {}), text: `${extra?.sql ?? ''}
      UPDATE lesson_completion_accounts SET total_xp = total_xp + $2,
      weekly_xp = (CASE WHEN weekly_xp_week = $3 THEN weekly_xp ELSE 0 END) + $2, weekly_xp_week = $3,
      crowns = crowns + $4, streak = COALESCE($5, streak), perfect_lessons = perfect_lessons + $6,
      last_activity_at = $7 WHERE user_id = $1`, values: [this.userId, write.xpEarned, write.weekKey, write.crownsEarned ?? 0,
      write.streak ?? null, write.perfectLessonsEarned ?? 0, write.confirmedAt,
      ...extra?.values ?? []] });
    if (rowCount !== 1) throw new Error('No se actualizo el saldo del ensayo.');
  }
}
