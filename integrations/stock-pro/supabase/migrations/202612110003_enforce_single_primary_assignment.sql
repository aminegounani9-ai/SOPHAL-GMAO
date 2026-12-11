create index if not exists iam_assignments_company_user_primary_idx
  on public.iam_assignments(company_id,user_id)
  where user_id is not null and is_active and is_primary;

create or replace function private.iam_assignments_enforce_single_primary()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.user_id is not null and new.is_active and new.is_primary then
    perform pg_advisory_xact_lock(hashtextextended(new.company_id::text || ':' || new.user_id::text, 0));
    update public.iam_assignments
       set is_primary = false, updated_at = now()
     where company_id = new.company_id
       and user_id = new.user_id
       and id is distinct from new.id
       and is_active
       and is_primary;
  end if;
  return new;
end;
$$;

drop trigger if exists iam_assignments_single_primary on public.iam_assignments;
create trigger iam_assignments_single_primary
before insert or update of company_id,user_id,is_active,is_primary
on public.iam_assignments
for each row execute function private.iam_assignments_enforce_single_primary();
