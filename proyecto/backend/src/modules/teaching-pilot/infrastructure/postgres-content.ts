import { randomUUID } from 'node:crypto';
import { PoolClient } from 'pg';
import { PilotCursor, PilotError, pageSize } from '../application/administration.js';
import { Draft } from '../application/content.js';
import { TeachingTransactions } from './teaching-transactions.js';

type Content = Draft & { id: string; archived: boolean; publishedRevisionId: string | null };
const select = `SELECT c.id,c.version,c.kind,c.title,c.position,c.elements,c.archived,
  (SELECT r.id FROM teaching_pilot_revisions r WHERE r.content_id=c.id ORDER BY r.version DESC LIMIT 1)
  AS "publishedRevisionId" FROM teaching_pilot_content c WHERE c.teacher_id=$1`;

export class PostgresContent extends TeachingTransactions {
  private readonly cursors = new PilotCursor();

  private async owned(db: PoolClient, actor: string, id: string): Promise<Content> {
    const { rows: [content] } = await db.query<Content>(select + ' AND c.id=$2', [actor, id]);
    if (!content) throw new PilotError('not_found');
    return content;
  }

  list(uid: string, cursor?: string) {
    return this.run(uid, 'teacher', false, async (db, actor) => {
      const scope = 'teacher-content:' + actor;
      const after = this.cursors.decode(cursor, scope, false);
      const { rows } = await db.query<Content>(select + ` AND ($2::integer IS NULL OR (c.position,c.id)>($2,$3::uuid))
        ORDER BY c.position,c.id LIMIT $4`, [actor, after?.position ?? null, after?.id ?? null, pageSize + 1]);
      const data = rows.slice(0, pageSize);
      const last = data.at(-1);
      return { data, nextCursor: rows.length > pageSize && last ?
        this.cursors.encode({ id: last.id, position: last.position }, scope) : null };
    });
  }

  get(uid: string, id: string) {
    return this.run(uid, 'teacher', false, (db, actor) => this.owned(db, actor, id));
  }

  create(uid: string, draft: Draft) {
    return this.run(uid, 'teacher', true, async (db, actor): Promise<Content> => {
      const id = randomUUID();
      await db.query(`INSERT INTO teaching_pilot_content (id,teacher_id,kind,title,position,elements)
        VALUES ($1,$2,$3,$4,$5,$6::jsonb)`, [id, actor, draft.kind, draft.title, draft.position, JSON.stringify(draft.elements)]);
      return { ...draft, id, version: 1, archived: false, publishedRevisionId: null };
    });
  }

  replace(uid: string, id: string, draft: Draft) {
    return this.run(uid, 'teacher', true, async (db, actor): Promise<Content> => {
      const current = await this.owned(db, actor, id);
      if (current.archived || current.version !== draft.version || current.kind !== draft.kind) throw new PilotError('conflict');
      await db.query(`UPDATE teaching_pilot_content SET title=$2,position=$3,elements=$4::jsonb,version=version+1
        WHERE id=$1`, [id, draft.title, draft.position, JSON.stringify(draft.elements)]);
      return { ...current, ...draft, version: current.version + 1 };
    });
  }

  changeState(uid: string, id: string, expected: number, action: 'publish' | 'archive') {
    return this.run(uid, 'teacher', true, async (db, actor): Promise<Content> => {
      const current = await this.owned(db, actor, id);
      if (current.version !== expected || current.archived) throw new PilotError('conflict');
      const version = current.version + 1;
      if (action === 'archive') {
        await db.query('UPDATE teaching_pilot_content SET archived=true,version=$2 WHERE id=$1', [id, version]);
        return { ...current, version, archived: true };
      }
      if (!current.elements.length) throw new PilotError('conflict');
      const publishedRevisionId = randomUUID();
      await db.query(`INSERT INTO teaching_pilot_revisions (id,content_id,version,title,elements)
        VALUES ($1,$2,$3,$4,$5::jsonb)`, [publishedRevisionId, id, version, current.title, JSON.stringify(current.elements)]);
      await db.query('UPDATE teaching_pilot_content SET version=$2 WHERE id=$1', [id, version]);
      return { ...current, version, publishedRevisionId };
    });
  }
}
