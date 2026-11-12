CREATE TABLE lesson_progress_snapshots (
  user_id UUID PRIMARY KEY REFERENCES app_users (id),
  source_updated_at TIMESTAMPTZ NOT NULL CHECK (isfinite(source_updated_at)),
  imported_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP CHECK (isfinite(imported_at))
);

CREATE TABLE lesson_progress_entries (
  user_id UUID NOT NULL REFERENCES lesson_progress_snapshots (user_id),
  lesson_id INTEGER NOT NULL REFERENCES course_lessons (id),
  is_completed BOOLEAN NOT NULL,
  best_score INTEGER NOT NULL CHECK (best_score >= 0),
  times_completed INTEGER NOT NULL CHECK (times_completed >= 0),
  progress_percent DOUBLE PRECISION NOT NULL CHECK (progress_percent BETWEEN 0 AND 1),
  last_completed_at TIMESTAMPTZ CHECK (isfinite(last_completed_at)),
  is_perfect BOOLEAN NOT NULL,
  PRIMARY KEY (user_id, lesson_id)
);
