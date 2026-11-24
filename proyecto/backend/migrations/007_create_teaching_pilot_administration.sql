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
