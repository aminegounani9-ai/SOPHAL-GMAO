create unique index if not exists idx_user_role_assignments_one_primary
 on public.user_role_assignments(company_id,user_id)
 where is_primary=true;