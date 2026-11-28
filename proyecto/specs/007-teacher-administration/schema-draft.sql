-- T01 draft only. Not registered in the backend migration runner.
CREATE TABLE teaching_pilot_accounts (
    user_id uuid PRIMARY KEY REFERENCES app_users(id),
    version integer NOT NULL DEFAULT 1 CHECK (version > 0)
);

CREATE TABLE teaching_pilot_groups (
    id uuid PRIMARY KEY,
    teacher_id uuid NOT NULL REFERENCES teaching_pilot_accounts(user_id),
    name text NOT NULL CHECK (char_length(btrim(name)) BETWEEN 1 AND 80),
    active boolean NOT NULL,
    version integer NOT NULL DEFAULT 1 CHECK (version > 0)
);
CREATE INDEX teaching_pilot_groups_teacher ON teaching_pilot_groups (teacher_id, id);

CREATE TABLE teaching_pilot_members (
    group_id uuid NOT NULL REFERENCES teaching_pilot_groups(id),
    student_id uuid NOT NULL REFERENCES teaching_pilot_accounts(user_id),
    PRIMARY KEY (group_id, student_id)
);
CREATE INDEX teaching_pilot_members_student ON teaching_pilot_members (student_id, group_id);

CREATE TABLE teaching_pilot_content (
    id uuid PRIMARY KEY,
    teacher_id uuid NOT NULL REFERENCES teaching_pilot_accounts(user_id),
    kind text NOT NULL CHECK (kind IN ('lesson', 'evaluation')),
    title text NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 120),
    position integer NOT NULL CHECK (position BETWEEN 0 AND 10000),
    elements jsonb NOT NULL CHECK (CASE WHEN jsonb_typeof(elements) = 'array'
        THEN jsonb_array_length(elements) <= 30 ELSE false END),
    version integer NOT NULL DEFAULT 1 CHECK (version > 0),
    archived boolean NOT NULL DEFAULT false
);
CREATE INDEX teaching_pilot_content_owner ON teaching_pilot_content (teacher_id, position, id);

CREATE TABLE teaching_pilot_revisions (
    id uuid PRIMARY KEY,
    content_id uuid NOT NULL REFERENCES teaching_pilot_content(id),
    version integer NOT NULL CHECK (version > 0),
    title text NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 120),
    elements jsonb NOT NULL CHECK (CASE WHEN jsonb_typeof(elements) = 'array'
        THEN jsonb_array_length(elements) BETWEEN 1 AND 30 ELSE false END),
    published_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (content_id, version)
);

CREATE TABLE teaching_pilot_assignments (
    id uuid PRIMARY KEY,
    group_id uuid NOT NULL REFERENCES teaching_pilot_groups(id),
    revision_id uuid NOT NULL REFERENCES teaching_pilot_revisions(id),
    UNIQUE (group_id, revision_id)
);

CREATE TABLE teaching_pilot_submissions (
    assignment_id uuid NOT NULL REFERENCES teaching_pilot_assignments(id),
    student_id uuid NOT NULL REFERENCES teaching_pilot_accounts(user_id),
    answers jsonb NOT NULL CHECK (CASE WHEN jsonb_typeof(answers) = 'array'
        THEN jsonb_array_length(answers) BETWEEN 1 AND 30 ELSE false END),
    correct integer NOT NULL CHECK (correct >= 0),
    total integer NOT NULL CHECK (total BETWEEN 1 AND 30 AND correct <= total),
    submitted_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (assignment_id, student_id)
);
CREATE INDEX teaching_pilot_submissions_student ON teaching_pilot_submissions (student_id, assignment_id);

CREATE TABLE teaching_pilot_audit (
    id uuid PRIMARY KEY,
    actor_id uuid NOT NULL REFERENCES teaching_pilot_accounts(user_id),
    resource_id uuid NOT NULL,
    action text NOT NULL CHECK (action IN ('account.updated', 'group.created', 'group.updated')),
    changes jsonb NOT NULL CHECK (CASE WHEN jsonb_typeof(changes) = 'array'
        THEN jsonb_array_length(changes) BETWEEN 1 AND 8 ELSE false END),
    occurred_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX teaching_pilot_audit_order ON teaching_pilot_audit (occurred_at DESC, id DESC);
