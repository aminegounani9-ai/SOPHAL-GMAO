create or replace function private.protect_company_owner_membership()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if old.role = 'owner' then
      raise exception 'Owner membership is protected and cannot be deleted'
        using errcode = '42501';
    end if;
    return old;
  end if;

  if old.role = 'owner'
     and (new.role is distinct from old.role
          or new.is_active is distinct from old.is_active) then
    raise exception 'Owner role and activation status are protected'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists protect_company_owner_membership on public.company_members;
create trigger protect_company_owner_membership
before update of role, is_active or delete on public.company_members
for each row execute function private.protect_company_owner_membership();

revoke all on function private.protect_company_owner_membership() from public, anon, authenticated;
