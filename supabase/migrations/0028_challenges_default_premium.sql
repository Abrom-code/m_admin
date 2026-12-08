-- ==============================================================================
-- 0028_challenges_default_premium.sql
-- Description: Sets is_premium default to true on leaderboard_challenges and
--              challenge_question_sets while keeping existing rows and manual
--              toggling intact.
-- ==============================================================================

ALTER TABLE IF EXISTS public.leaderboard_challenges
  ALTER COLUMN is_premium SET DEFAULT true;

ALTER TABLE IF EXISTS public.challenge_question_sets
  ALTER COLUMN is_premium SET DEFAULT true;
