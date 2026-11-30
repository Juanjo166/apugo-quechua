import { randomUUID } from 'node:crypto';
import { PoolClient } from 'pg';
import { pageSize, PilotCursor, PilotError } from '../application/administration.js';
import { Answer, Question, score } from '../application/evaluations.js';
import { TeachingTransactions } from './teaching-transactions.js';

type Assignment = { id: string; groupId: string; revisionId: string; title: string; questions: Question[] };
type Result = { assignmentId: string; correct: number; total: number; submittedAt: Date };
const studentAssignments = `SELECT a.id,a.group_id AS "groupId",a.revision_id AS "revisionId",r.title,r.elements AS questions
  FROM teaching_pilot_assignments a JOIN teaching_pilot_revisions r ON r.id=a.revision_id
  JOIN teaching_pilot_groups g ON g.id=a.group_id AND g.active
  JOIN app_users t ON t.id=g.teacher_id AND t.role='teacher' AND t.status='active'
  JOIN teaching_pilot_members m ON m.group_id=g.id AND m.student_id=$1`;
const submission = `SELECT assignment_id AS "assignmentId",correct,total,submitted_at AS "submittedAt",answers
  FROM teaching_pilot_submissions WHERE assignment_id=$1 AND student_id=$2`;

function publicAssignment(a: Assignment) {
  return { id: a.id, groupId: a.groupId, revisionId: a.revisionId, title: a.title,
    questions: a.questions.map(q => ({ kind: q.kind, id: q.id, prompt: q.prompt,
      ...(q.image ? { image: q.image } : {}),
      options: q.options.map(o => ({ id: o.id, text: o.text })) })) };
}

function receipt(r: Result) {
  return { assignmentId: r.assignmentId, correct: r.correct, total: r.total, submittedAt: r.submittedAt };
}

export class PostgresEvaluations extends TeachingTransactions {
  private readonly cursors = new PilotCursor();

  assign(uid: string, groupId: string, revisionId: string) {
    return this.run(uid, 'teacher', true, async (db, actor) => {
      await this.requireGroup(db, actor, groupId);
      const { rows: [revision] } = await db.query<{ title: string; questions: Question[]; archived: boolean }>(`
        SELECT r.title,r.elements AS questions,c.archived FROM teaching_pilot_revisions r
        JOIN teaching_pilot_content c ON c.id=r.content_id AND c.kind='evaluation'
        WHERE r.id=$1 AND c.teacher_id=$2`, [revisionId, actor]);
      if (!revision) throw new PilotError('not_found');
      if (revision.archived) throw new PilotError('conflict');
      const id = randomUUID();
      const inserted = await db.query(`INSERT INTO teaching_pilot_assignments (id,group_id,revision_id)
        VALUES ($1,$2,$3) ON CONFLICT (group_id,revision_id) DO NOTHING`, [id, groupId, revisionId]);
      if (!inserted.rowCount) throw new PilotError('conflict');
      return publicAssignment({ id, groupId, revisionId, ...revision });
    });
  }

  list(uid: string, cursor?: string) {
    return this.run(uid, 'student', false, async (db, actor) => {
      const scope = 'student-assignments:' + actor;
      const after = this.cursors.decode(cursor, scope, false);
      const { rows } = await db.query<Assignment>(studentAssignments +
        ' WHERE ($2::uuid IS NULL OR a.id>$2) ORDER BY a.id LIMIT $3', [actor, after?.id ?? null, pageSize + 1]);
      return { data: rows.slice(0, pageSize).map(publicAssignment),
        nextCursor: rows.length > pageSize ? this.cursors.encode({ id: rows[pageSize - 1].id }, scope) : null };
    });
  }

  get(uid: string, id: string) {
    return this.run(uid, 'student', false, async (db, actor) => publicAssignment(await this.accessible(db, actor, id)));
  }

  result(uid: string, id: string) {
    return this.run(uid, 'student', false, async (db, actor) => {
      await this.accessible(db, actor, id);
      const { rows: [previous] } = await db.query<Result>(submission, [id, actor]);
      if (!previous) throw new PilotError('not_found');
      return receipt(previous);
    });
  }

  submit(uid: string, id: string, answers: Answer[]) {
    return this.run(uid, 'student', true, async (db, actor) => {
      const assignment = await this.accessible(db, actor, id);
      const correct = score(assignment.questions, answers);
      const { rows: [previous] } = await db.query<Result & { matches: boolean }>(`
        SELECT s.*,s.answers=$3::jsonb AS matches FROM (${submission}) s`, [id, actor, JSON.stringify(answers)]);
      if (previous) {
        if (!previous.matches) throw new PilotError('conflict');
        return receipt(previous);
      }
      const { rows: [created] } = await db.query<Result>(`
        INSERT INTO teaching_pilot_submissions (assignment_id,student_id,answers,correct,total)
        VALUES ($1,$2,$3::jsonb,$4,$5) RETURNING assignment_id AS "assignmentId",correct,total,submitted_at AS "submittedAt"`,
      [id, actor, JSON.stringify(answers), correct, assignment.questions.length]);
      return receipt(created);
    });
  }

  report(uid: string, id: string, cursor?: string) {
    return this.run(uid, 'teacher', false, async (db, actor) => {
      await this.requireGroup(db, actor, id);
      const scope = 'group-report:' + actor + ':' + id;
      const after = this.cursors.decode(cursor, scope, false);
      const { rows } = await db.query<{ studentId: string }>(`
        SELECT m.student_id AS "studentId",p.source_updated_at AS "sourceUpdatedAt",
          btrim(rp.display_name) AS "displayName",
          COALESCE((SELECT jsonb_agg(jsonb_build_object('lessonId',l.lesson_id,'completed',l.is_completed,
            'progressPercent',l.progress_percent) ORDER BY l.lesson_id)
            FROM lesson_progress_entries l WHERE l.user_id=m.student_id),
          -- SDD-011: sin progreso importado, usa las lecciones registradas en el despliegue (SDD-009).
          (SELECT jsonb_agg(jsonb_build_object('lessonId',c.lesson_id,'completed',c.is_completed,
            'progressPercent',c.progress_percent) ORDER BY c.lesson_id)
            FROM lesson_completion_progress c WHERE c.user_id=m.student_id),'[]'::jsonb) AS lessons,
          COALESCE((SELECT jsonb_agg(jsonb_build_object('assignmentId',s.assignment_id,'correct',s.correct,
            'total',s.total,'submittedAt',to_char(s.submitted_at AT TIME ZONE 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"'))
            ORDER BY s.submitted_at DESC,s.assignment_id DESC)
            FROM (SELECT e.* FROM teaching_pilot_submissions e
              JOIN teaching_pilot_assignments a ON a.id=e.assignment_id AND a.group_id=m.group_id
              WHERE e.student_id=m.student_id ORDER BY e.submitted_at DESC,e.assignment_id DESC LIMIT 25) s
            ),'[]'::jsonb) AS evaluations
        FROM teaching_pilot_members m JOIN app_users u ON u.id=m.student_id AND u.role='student' AND u.status='active'
        LEFT JOIN lesson_progress_snapshots p ON p.user_id=m.student_id
        LEFT JOIN trial_ranking_profiles rp ON rp.user_id=m.student_id
        WHERE m.group_id=$1 AND ($2::uuid IS NULL OR m.student_id>$2) ORDER BY m.student_id LIMIT $3`,
      [id, after?.id ?? null, pageSize + 1]);
      return { data: rows.slice(0, pageSize),
        nextCursor: rows.length > pageSize ? this.cursors.encode({ id: rows[pageSize - 1].studentId }, scope) : null };
    });
  }

  private async accessible(db: PoolClient, actor: string, id: string) {
    const { rows: [row] } = await db.query<Assignment>(studentAssignments + ' WHERE a.id=$2', [actor, id]);
    if (!row) throw new PilotError('not_found');
    return row;
  }

  private async requireGroup(db: PoolClient, actor: string, id: string) {
    const { rowCount } = await db.query('SELECT 1 FROM teaching_pilot_groups WHERE id=$1 AND teacher_id=$2 AND active', [id, actor]);
    if (!rowCount) throw new PilotError('not_found');
  }
}
