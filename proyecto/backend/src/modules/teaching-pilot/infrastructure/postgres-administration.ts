import { randomInt, randomUUID } from 'node:crypto';
import { PoolClient } from 'pg';
import { AccountInput, GroupInput, PageKey, pageSize, PilotCursor, PilotError } from '../application/administration.js';
import { TeachingTransactions } from './teaching-transactions.js';

type Account = AccountInput & { id: string };
type Group = GroupInput & { id: string; joinCode?: string | null };
type StudentClass = { id: string; name: string; joinCode: string | null };

/** Alfabeto de codigos de clase: sin 0/O ni 1/I para dictarlos sin errores. */
const codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
export const newJoinCode = () => Array.from({ length: 6 }, () => codeAlphabet[randomInt(codeAlphabet.length)]).join('');
type Change = { field: string; before: string | null; after: string | null };
type Audit = { id: string; actorId: string; resourceId: string; action: string; occurredAt: string; changes: Change[] };
const groupSelect = (activeStudentsOnly: boolean) => `SELECT g.id, g.version, g.name, g.teacher_id AS "teacherId", g.active,
  g.join_code AS "joinCode",
  ARRAY(SELECT m.student_id FROM teaching_pilot_members m JOIN app_users a ON a.id=m.student_id
    WHERE m.group_id=g.id ${activeStudentsOnly ? "AND a.status='active' AND a.role='student'" : ''} ORDER BY m.student_id) AS "studentIds"
  FROM teaching_pilot_groups g`;

export class PostgresAdministration extends TeachingTransactions {
  private readonly cursors = new PilotCursor();

  private page<T extends { id: string }>(rows: T[], scope: string, key: (row: T) => PageKey = row => ({ id: row.id })) {
    const data = rows.slice(0, pageSize);
    return { data, nextCursor: rows.length > pageSize ? this.cursors.encode(key(data[data.length - 1]), scope) : null };
  }

  whoAmI(uid: string) {
    return this.identify(uid).then(role => ({ role }));
  }

  listAccounts(uid: string, cursor?: string) {
    return this.run(uid, 'admin', false, async (db, actor) => {
      const scope = 'accounts:' + actor;
      const after = this.cursors.decode(cursor, scope, false);
      const { rows } = await db.query<Account>(`SELECT a.id,a.role,a.status,p.version FROM app_users a
        JOIN teaching_pilot_accounts p ON p.user_id=a.id WHERE ($1::uuid IS NULL OR a.id>$1) ORDER BY a.id LIMIT $2`,
      [after?.id ?? null, pageSize + 1]);
      return this.page(rows, scope);
    });
  }

  listGroups(uid: string, teacher: boolean, cursor?: string) {
    return this.run(uid, teacher ? 'teacher' : 'admin', false, async (db, actor) => {
      const scope = (teacher ? 'teacher-groups:' : 'admin-groups:') + actor;
      const after = this.cursors.decode(cursor, scope, false);
      const { rows } = await db.query<Group>(groupSelect(teacher) + ` WHERE ($1::uuid IS NULL OR g.id>$1)
        AND ($2::uuid IS NULL OR (g.teacher_id=$2 AND g.active)) ORDER BY g.id LIMIT $3`,
      [after?.id ?? null, teacher ? actor : null, pageSize + 1]);
      return this.page(rows, scope);
    });
  }

  listAudit(uid: string, cursor?: string) {
    return this.run(uid, 'admin', false, async (db, actor) => {
      const scope = 'audit:' + actor;
      const after = this.cursors.decode(cursor, scope, true);
      const { rows } = await db.query<Audit>(`SELECT id, actor_id AS "actorId", resource_id AS "resourceId", action, changes,
        to_char(occurred_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS "occurredAt" FROM teaching_pilot_audit
        WHERE ($1::timestamptz IS NULL OR (occurred_at,id)<($1,$2::uuid))
        ORDER BY occurred_at DESC,id DESC LIMIT $3`, [after?.at ?? null, after?.id ?? null, pageSize + 1]);
      return this.page(rows, scope, row => ({ id: row.id, at: row.occurredAt }));
    });
  }

  updateAccount(uid: string, id: string, input: AccountInput) {
    return this.run(uid, 'admin', true, async (db, actor) => {
      const { rows: [current] } = await db.query<Account>(`SELECT a.id,a.role,a.status,p.version FROM app_users a
        JOIN teaching_pilot_accounts p ON p.user_id=a.id WHERE a.id=$1`, [id]);
      if (!current) throw new PilotError('not_found');
      if (id === actor) throw new PilotError('forbidden');
      if (current.version !== input.version) throw new PilotError('conflict');
      const changes = this.changes(current, input, ['role', 'status']);
      if (!changes.length) return current;
      if (current.role === 'admin' && current.status === 'active' &&
          (input.role !== 'admin' || input.status !== 'active')) {
        const { rowCount } = await db.query(`SELECT 1 FROM app_users a JOIN teaching_pilot_accounts p ON p.user_id=a.id
          WHERE a.id<>$1 AND a.role='admin' AND a.status='active' LIMIT 1`, [id]);
        if (!rowCount) throw new PilotError('conflict');
      }
      await db.query('UPDATE app_users SET role=$2,status=$3 WHERE id=$1', [id, input.role, input.status]);
      await db.query('UPDATE teaching_pilot_accounts SET version=version+1 WHERE user_id=$1', [id]);
      await this.audit(db, actor, id, 'account.updated', changes);
      return { id, role: input.role, status: input.status, version: current.version + 1 };
    });
  }

  saveGroup(uid: string, id: string | undefined, input: GroupInput) {
    return this.run(uid, 'admin', true, async (db, actor) => {
      const { rows: [current] } = id ? await db.query<Group>(
        groupSelect(false) + ' WHERE g.id=$1', [id]) : { rows: [] };
      if (id && !current) throw new PilotError('not_found');
      if (current && input.version !== current.version) throw new PilotError('conflict');
      const students = input.studentIds;
      const changes = this.changes(current, input, ['name', 'teacherId', 'active']);
      const added = students.filter(student => !current?.studentIds.includes(student));
      const removed = (current?.studentIds ?? []).filter(student => !students.includes(student));
      if (added.length) changes.push({ field: 'addedStudentIds', before: null, after: JSON.stringify(added) });
      if (removed.length) changes.push({ field: 'removedStudentIds', before: JSON.stringify(removed), after: null });
      if (current && !changes.length) return current;
      const { rows: participants } = await db.query<Pick<Account, 'id' | 'role' | 'status'>>(`SELECT a.id,a.role,a.status
        FROM app_users a JOIN teaching_pilot_accounts p ON p.user_id=a.id WHERE a.id=ANY($1::uuid[])`,
      [[input.teacherId, ...students]]);
      if (!participants.some(a => a.id === input.teacherId && a.role === 'teacher' && a.status === 'active') ||
          students.some(student => !participants.some(a => a.id === student && a.role === 'student' && a.status === 'active'))) {
        throw new PilotError('conflict');
      }
      const groupId = id ?? randomUUID();
      const version = (current?.version ?? 0) + 1;
      await db.query(`INSERT INTO teaching_pilot_groups (id,teacher_id,name,active,version) VALUES ($1,$2,$3,$4,$5)
        ON CONFLICT (id) DO UPDATE SET teacher_id=EXCLUDED.teacher_id,name=EXCLUDED.name,active=EXCLUDED.active,version=EXCLUDED.version`,
      [groupId, input.teacherId, input.name, input.active, version]);
      await db.query('DELETE FROM teaching_pilot_members WHERE group_id=$1 AND student_id=ANY($2::uuid[])', [groupId, removed]);
      await db.query('INSERT INTO teaching_pilot_members SELECT $1, unnest($2::uuid[])', [groupId, added]);
      await this.audit(db, actor, groupId, current ? 'group.updated' : 'group.created', changes);
      return { ...input, id: groupId, version, joinCode: current?.joinCode ?? null };
    });
  }

  /** SDD-011: la propia cuenta elige ser profesor o estudiante. Las cuentas
   * de administrador no cambian por esta via. */
  selectRole(uid: string, role: 'teacher' | 'student') {
    return this.runSelf(uid, async (db, self) => {
      if (self.role === 'admin') throw new PilotError('forbidden');
      await db.query('INSERT INTO teaching_pilot_accounts (user_id) VALUES ($1) ON CONFLICT (user_id) DO NOTHING', [self.id]);
      if (self.role !== role) {
        await db.query('UPDATE app_users SET role=$2 WHERE id=$1', [self.id, role]);
        await db.query('UPDATE teaching_pilot_accounts SET version=version+1 WHERE user_id=$1', [self.id]);
        await this.audit(db, self.id, self.id, 'account.updated', [{ field: 'role', before: self.role, after: role }]);
      }
      return { role };
    });
  }

  /** El profesor crea una clase propia con un codigo unico para unirse. */
  createClass(uid: string, name: string) {
    return this.run(uid, 'teacher', true, async (db, actor) => {
      let joinCode = newJoinCode();
      for (let attempt = 0; ; attempt++) {
        const { rowCount } = await db.query('SELECT 1 FROM teaching_pilot_groups WHERE join_code=$1', [joinCode]);
        if (!rowCount) break;
        if (attempt >= 10) throw new PilotError('conflict');
        joinCode = newJoinCode();
      }
      const id = randomUUID();
      await db.query(`INSERT INTO teaching_pilot_groups (id,teacher_id,name,active,version,join_code)
        VALUES ($1,$2,$3,true,1,$4)`, [id, actor, name, joinCode]);
      await this.audit(db, actor, id, 'group.created', [{ field: 'name', before: null, after: name }]);
      return { id, version: 1, name, teacherId: actor, studentIds: [], active: true, joinCode };
    });
  }

  /** El estudiante se une con el codigo; repetirlo no duplica la membresia. */
  joinClass(uid: string, code: string) {
    return this.run(uid, 'student', true, async (db, actor) => {
      const { rows: [group] } = await db.query<StudentClass>(`SELECT id, name, join_code AS "joinCode"
        FROM teaching_pilot_groups WHERE join_code=$1 AND active`, [code]);
      if (!group) throw new PilotError('not_found');
      const { rowCount } = await db.query(`INSERT INTO teaching_pilot_members (group_id, student_id) VALUES ($1,$2)
        ON CONFLICT DO NOTHING`, [group.id, actor]);
      if (rowCount) {
        await db.query('UPDATE teaching_pilot_groups SET version=version+1 WHERE id=$1', [group.id]);
        await this.audit(db, actor, group.id, 'group.updated',
          [{ field: 'addedStudentIds', before: null, after: JSON.stringify([actor]) }]);
      }
      return group;
    });
  }

  /** Clases activas a las que pertenece el estudiante. */
  listStudentClasses(uid: string) {
    return this.run(uid, 'student', false, async (db, actor) => {
      const { rows } = await db.query<StudentClass>(`SELECT g.id, g.name, g.join_code AS "joinCode"
        FROM teaching_pilot_groups g JOIN teaching_pilot_members m ON m.group_id=g.id
        WHERE m.student_id=$1 AND g.active ORDER BY g.name, g.id LIMIT 50`, [actor]);
      return { data: rows, nextCursor: null };
    });
  }

  private changes<T extends object>(old: T | undefined, next: T, fields: (keyof T & string)[]): Change[] {
    return fields.filter(field => !old || old[field] !== next[field])
      .map(field => ({ field, before: old ? String(old[field]) : null, after: String(next[field]) }));
  }

  private async audit(db: PoolClient, actor: string, resource: string, action: string, changes: Change[]) {
    await db.query(`INSERT INTO teaching_pilot_audit (id,actor_id,resource_id,action,changes)
      VALUES ($1,$2,$3,$4,$5::jsonb)`, [randomUUID(), actor, resource, action, JSON.stringify(changes)]);
  }
}
