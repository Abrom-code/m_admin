-- ==============================================================================
-- 0027_notifications_target_status.sql
-- Adds status-level audience targeting (`target_status`) to `public.notifications`
-- and updates Row-Level Security so status-targeted notifications (e.g.
-- 'inactive', 'pending', 'active') are only readable by matching students.
-- Safe and idempotent to run in Supabase SQL Editor.
-- ==============================================================================

BEGIN;

-- 1. Add target_status column ('inactive' | 'pending' | 'active' | NULL for all)
ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS target_status text;

CREATE INDEX IF NOT EXISTS idx_notifications_target_status
  ON public.notifications (target_status, created_at DESC);

-- 2. Backfill any rows that already recorded payload->>'target_status'
UPDATE public.notifications
SET target_status = lower(trim(payload->>'target_status'))
WHERE target_status IS NULL
  AND coalesce(trim(payload->>'target_status'), '') <> ''
  AND lower(trim(payload->>'target_status')) NOT IN ('all', 'both');

-- 3. Restrict broadcast SELECT access to matching subscription status
DROP POLICY IF EXISTS "Users can view targeted or broadcast notifications" ON public.notifications;
CREATE POLICY "Users can view targeted or broadcast notifications" ON public.notifications
  FOR SELECT USING (
    public.is_admin()
    OR auth.uid() = user_id
    OR (
      user_id IS NULL
      AND (
        coalesce(nullif(trim(target_status), ''), nullif(trim(payload->>'target_status'), '')) IS NULL
        OR EXISTS (
          SELECT 1
          FROM public.users u
          WHERE u.id = auth.uid()
            AND (
              CASE
                WHEN lower(coalesce(u.subscription_status, 'inactive')) = 'active'
                     AND (u.subscription_expires_at IS NULL OR u.subscription_expires_at > now())
                  THEN 'active'
                WHEN lower(coalesce(u.subscription_status, 'inactive')) = 'pending'
                  THEN 'pending'
                ELSE 'inactive'
              END
            ) = lower(
              coalesce(nullif(trim(target_status), ''), nullif(trim(payload->>'target_status'), ''))
            )
        )
      )
    )
  );

COMMIT;
