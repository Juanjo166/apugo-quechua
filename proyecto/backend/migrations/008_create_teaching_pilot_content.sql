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

CREATE FUNCTION prevent_teaching_revision_changes() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'Published teaching revisions are immutable' USING ERRCODE = '23514';
END;
$$;

CREATE TRIGGER teaching_pilot_revisions_immutable
    BEFORE UPDATE OR DELETE ON teaching_pilot_revisions
    FOR EACH ROW EXECUTE FUNCTION prevent_teaching_revision_changes();
