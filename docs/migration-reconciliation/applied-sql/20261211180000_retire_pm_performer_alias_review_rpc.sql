-- Retire the obsolete manual PM performer-alias review workflow.
-- Historical pm_realisees rows and technician_personnel_id links are preserved.
DROP FUNCTION IF EXISTS public.iam_confirm_pm_performer_alias(uuid, text, text, uuid, text);
