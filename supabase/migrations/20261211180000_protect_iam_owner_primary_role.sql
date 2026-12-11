-- Keep the active Owner's role assignment primary as well as non-removable.
-- This prevents the application from accidentally losing Owner UI access while
-- private.iam_is_active_owner continues to protect backend authorization.

create or replace function private.protect_iam_owner_role()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
declare
  old_key text;
  new_key text;
begin
  select role_key into old_key
  from public.iam_roles
  where id=old.role_id and company_id=old.company_id;

  if old_key='owner' then
    if tg_op='DELETE' then
      raise insufficient_privilege using message='The Owner role assignment is protected.';
    end if;

    select role_key into new_key
    from public.iam_roles
    where id=new.role_id and company_id=new.company_id;

    if new_key is distinct from 'owner'
       or new.user_id is distinct from old.user_id
       or new.company_id is distinct from old.company_id
       or new.is_primary is distinct from true then
      raise insufficient_privilege using message='The active Owner role assignment cannot be downgraded, transferred, or made secondary.';
    end if;
  end if;

  return case when tg_op='DELETE' then old else new end;
end;
$$;

-- Transaction-safe regression check: the active Owner must remain primary.
do $
declare
  c uuid := '496c6d2b-df22-4859-af96-48196b0a39c3';
  owner_id uuid;
begin
  select ur.user_id into owner_id
  from public.iam_user_roles ur
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  join public.company_members cm on cm.company_id=ur.company_id and cm.user_id=ur.user_id
  where ur.company_id=c and r.role_key='owner' and cm.is_active and ur.is_primary
  limit 1;
  if owner_id is null then raise exception 'Active Owner not found.'; end if;

  begin
    update public.iam_user_roles
       set is_primary=false
     where company_id=c and user_id=owner_id and is_primary=true;
    raise exception 'Owner primary-role protection test failed.';
  exception when insufficient_privilege then
    null;
  end;

  if not exists(
    select 1 from public.iam_user_roles ur
    join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
    where ur.company_id=c and ur.user_id=owner_id and r.role_key='owner' and ur.is_primary=true
  ) then
    raise exception 'Owner primary role was not preserved after protection test.';
  end if;
end;
$;
