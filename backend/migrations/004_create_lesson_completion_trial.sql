CREATE TABLE lesson_completion_accounts (
  user_id UUID PRIMARY KEY REFERENCES app_users (id),
  source_updated_at TIMESTAMPTZ NOT NULL CHECK (isfinite(source_updated_at)),
  total_xp BIGINT NOT NULL CHECK (total_xp >= 0),
  weekly_xp BIGINT NOT NULL CHECK (weekly_xp BETWEEN 0 AND total_xp),
  weekly_xp_week DATE NOT NULL CHECK (isfinite(weekly_xp_week) AND EXTRACT(ISODOW FROM weekly_xp_week) = 1),
  crowns INTEGER NOT NULL CHECK (crowns >= 0),
  streak INTEGER NOT NULL CHECK (streak >= 0),
  perfect_lessons INTEGER NOT NULL CHECK (perfect_lessons >= 0),
  last_activity_at TIMESTAMPTZ CHECK (isfinite(last_activity_at))
);

CREATE TABLE lesson_completion_progress (
  user_id UUID NOT NULL REFERENCES lesson_completion_accounts (user_id),
  lesson_id INTEGER NOT NULL REFERENCES course_lessons (id),
  is_completed BOOLEAN NOT NULL,
  best_score INTEGER NOT NULL CHECK (best_score >= 0),
  times_completed INTEGER NOT NULL CHECK (times_completed >= 0),
  progress_percent DOUBLE PRECISION NOT NULL CHECK (progress_percent BETWEEN 0 AND 1),
  last_completed_at TIMESTAMPTZ CHECK (isfinite(last_completed_at)),
  is_perfect BOOLEAN NOT NULL,
  PRIMARY KEY (user_id, lesson_id)
);

CREATE TABLE lesson_completion_attempts (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES lesson_completion_accounts (user_id),
  lesson_id INTEGER NOT NULL REFERENCES course_lessons (id),
  exercise_version TEXT NOT NULL CHECK (exercise_version ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
  policy_version TEXT NOT NULL CHECK (policy_version ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
  started_at TIMESTAMPTZ NOT NULL CHECK (isfinite(started_at)),
  expires_at TIMESTAMPTZ NOT NULL CHECK (isfinite(expires_at) AND expires_at > started_at)
);

CREATE INDEX lesson_completion_attempts_user_idx ON lesson_completion_attempts (user_id);

CREATE TABLE lesson_completion_receipts (
  attempt_id UUID PRIMARY KEY REFERENCES lesson_completion_attempts (id),
  answers_hash BYTEA NOT NULL CHECK (octet_length(answers_hash) = 32),
  confirmed_at TIMESTAMPTZ NOT NULL CHECK (isfinite(confirmed_at)),
  score INTEGER NOT NULL CHECK (score >= 0),
  xp_earned INTEGER NOT NULL CHECK (xp_earned BETWEEN 0 AND score),
  first_completion BOOLEAN NOT NULL,
  attempt_is_perfect BOOLEAN NOT NULL,
  best_score INTEGER NOT NULL CHECK (best_score >= score),
  times_completed INTEGER NOT NULL CHECK (times_completed > 0),
  progress_is_perfect BOOLEAN NOT NULL CHECK (NOT attempt_is_perfect OR progress_is_perfect),
  CHECK (NOT first_completion OR xp_earned = score)
);
