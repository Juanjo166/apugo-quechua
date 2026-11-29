-- Sprint 3 (Supabase): la API REST de Supabase expone el esquema public con una
-- clave publica. Sin politicas, RLS bloquea a esos roles; el backend se conecta
-- como dueno de las tablas y no queda afectado.
ALTER TABLE schema_migrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE course_lessons ENABLE ROW LEVEL SECURITY;
ALTER TABLE lesson_progress_snapshots ENABLE ROW LEVEL SECURITY;
ALTER TABLE lesson_progress_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE lesson_completion_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE lesson_completion_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE lesson_completion_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE lesson_completion_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE practice_reward_state ENABLE ROW LEVEL SECURITY;
ALTER TABLE dialogue_first_completions ENABLE ROW LEVEL SECURITY;
ALTER TABLE activity_reward_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE timed_practice_answers ENABLE ROW LEVEL SECURITY;
ALTER TABLE activity_reward_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE trial_ranking_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_audit ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_content ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_revisions ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE teaching_pilot_submissions ENABLE ROW LEVEL SECURITY;
