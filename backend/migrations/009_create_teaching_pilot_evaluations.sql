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
