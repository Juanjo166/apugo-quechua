CREATE TABLE practice_reward_state (
  user_id UUID PRIMARY KEY REFERENCES lesson_completion_accounts (user_id),
  practice_day DATE CHECK (isfinite(practice_day)),
  xp_used INTEGER NOT NULL CHECK (xp_used BETWEEN 0 AND 200),
  sessions_completed INTEGER NOT NULL CHECK (sessions_completed >= 0),
  CHECK (practice_day IS NOT NULL OR xp_used = 0)
);

CREATE TABLE dialogue_first_completions (
  user_id UUID NOT NULL REFERENCES lesson_completion_accounts (user_id),
  dialogue_id INTEGER NOT NULL CHECK (dialogue_id > 0),
  first_completed_at TIMESTAMPTZ NOT NULL CHECK (isfinite(first_completed_at)),
  PRIMARY KEY (user_id, dialogue_id)
);

CREATE TABLE activity_reward_attempts (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES lesson_completion_accounts (user_id),
  kind TEXT NOT NULL CHECK (kind IN ('practice', 'dialogue')),
  practice_mode TEXT CHECK (practice_mode IN ('mistakes', 'review', 'timed')),
  dialogue_id INTEGER CHECK (dialogue_id > 0),
  content_version TEXT NOT NULL CHECK (content_version ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
  policy_version TEXT NOT NULL CHECK (policy_version ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
  started_at TIMESTAMPTZ NOT NULL CHECK (isfinite(started_at)),
  play_ends_at TIMESTAMPTZ CHECK (isfinite(play_ends_at)),
  expires_at TIMESTAMPTZ NOT NULL CHECK (isfinite(expires_at) AND expires_at > started_at),
  UNIQUE (id, kind),
  UNIQUE (id, practice_mode),
  CHECK ((kind = 'practice' AND practice_mode IS NOT NULL AND dialogue_id IS NULL) OR
         (kind = 'dialogue' AND practice_mode IS NULL AND dialogue_id IS NOT NULL)),
  CHECK (CASE WHEN practice_mode = 'timed' THEN play_ends_at IS NOT NULL AND
         play_ends_at = started_at + INTERVAL '60 seconds' AND expires_at > play_ends_at
         ELSE play_ends_at IS NULL END)
);

CREATE INDEX activity_reward_attempts_user_idx ON activity_reward_attempts (user_id, started_at);

CREATE TABLE timed_practice_answers (
  attempt_id UUID NOT NULL,
  practice_mode TEXT NOT NULL DEFAULT 'timed' CHECK (practice_mode = 'timed'),
  sequence INTEGER NOT NULL CHECK (sequence BETWEEN 1 AND 128),
  exercise_id TEXT NOT NULL CHECK (exercise_id ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
  option_id TEXT NOT NULL CHECK (option_id ~ '^[a-z0-9][a-z0-9-]{0,63}$'),
  accepted_at TIMESTAMPTZ NOT NULL CHECK (isfinite(accepted_at)),
  PRIMARY KEY (attempt_id, sequence),
  FOREIGN KEY (attempt_id, practice_mode) REFERENCES activity_reward_attempts (id, practice_mode)
);

CREATE TABLE activity_reward_receipts (
  attempt_id UUID PRIMARY KEY,
  kind TEXT NOT NULL,
  answers_hash BYTEA NOT NULL CHECK (octet_length(answers_hash) = 32),
  confirmed_at TIMESTAMPTZ NOT NULL CHECK (isfinite(confirmed_at)),
  score INTEGER NOT NULL CHECK (score >= 0),
  xp_earned INTEGER NOT NULL CHECK (xp_earned BETWEEN 0 AND score),
  remaining_today INTEGER CHECK (remaining_today BETWEEN 0 AND 200),
  first_completion BOOLEAN,
  first_completed_at TIMESTAMPTZ CHECK (isfinite(first_completed_at) AND first_completed_at <= confirmed_at),
  FOREIGN KEY (attempt_id, kind) REFERENCES activity_reward_attempts (id, kind),
  CHECK ((kind = 'practice' AND remaining_today IS NOT NULL AND first_completion IS NULL AND first_completed_at IS NULL) OR
         (kind = 'dialogue' AND remaining_today IS NULL AND first_completion IS NOT NULL AND first_completed_at IS NOT NULL)),
  CHECK (NOT first_completion OR (xp_earned = score AND first_completed_at = confirmed_at))
);

CREATE TABLE trial_ranking_profiles (
  user_id UUID PRIMARY KEY REFERENCES lesson_completion_accounts (user_id),
  ranking_id UUID NOT NULL UNIQUE,
  display_name TEXT NOT NULL CHECK (char_length(btrim(display_name)) BETWEEN 1 AND 40 AND display_name !~ '[[:cntrl:]]')
);
