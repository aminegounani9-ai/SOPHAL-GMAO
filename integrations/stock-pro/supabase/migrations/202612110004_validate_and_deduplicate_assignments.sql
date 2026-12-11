do $$
begin
  if not exists (select 1 from pg_constraint where conname='iam_assignments_valid_period_check') then
    alter table public.iam_assignments
      add constraint iam_assignments_valid_period_check
      check (valid_until is null or valid_until >= valid_from) not valid;
  end if;
end $$;
alter table public.iam_assignments validate constraint iam_assignments_valid_period_check;

create unique index if not exists iam_assignments_active_user_unit_function_uidx
  on public.iam_assignments(company_id,user_id,unit_node_id,lower(btrim(coalesce(function_name,''))))
  where user_id is not null and unit_node_id is not null and is_active;
