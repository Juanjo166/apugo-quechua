CREATE INDEX lesson_completion_accounts_total_xp_idx
  ON lesson_completion_accounts (total_xp DESC);

CREATE INDEX lesson_completion_accounts_weekly_xp_idx
  ON lesson_completion_accounts (weekly_xp_week, weekly_xp DESC)
  WHERE weekly_xp > 0;

ALTER TABLE trial_ranking_profiles
  ADD CONSTRAINT trial_ranking_id_not_account_id CHECK (ranking_id <> user_id);
