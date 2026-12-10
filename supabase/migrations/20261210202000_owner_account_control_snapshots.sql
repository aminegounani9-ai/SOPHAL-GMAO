-- Private operational snapshot used by the Owner-only account disable/enable workflow.
-- It preserves which company memberships were active before a global disable.
CREATE TABLE public.platform_user_account_controls (
  user_id uuid PRIMARY KEY,
  disabled_by uuid NOT NULL,
  disabled_at timestamptz NOT NULL DEFAULT now(),
  previous_active_company_ids uuid[] NOT NULL DEFAULT '{}'::uuid[],
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.platform_user_account_controls ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.platform_user_account_controls FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.platform_user_account_controls TO service_role;
