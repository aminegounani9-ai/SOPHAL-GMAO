drop trigger if exists protect_owner_membership on public.company_members;
drop function if exists private.protect_owner_membership();

drop trigger if exists protect_company_owner_membership on public.company_members;
create or replace function private.protect_company_owner_membership()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
 if tg_op='DELETE' then
  if private.iam_is_owner(old.company_id,old.user_id) then
   raise exception 'Owner membership is protected and cannot be deleted' using errcode='42501';
  end if;
  return old;
 end if;
 if private.iam_is_owner(old.company_id,old.user_id) and (
  new.user_id is distinct from old.user_id
  or new.company_id is distinct from old.company_id
  or new.is_active is distinct from old.is_active
  or new.reports_to_user_id is distinct from old.reports_to_user_id
 ) then
  raise exception 'Owner identity, membership and reporting line are protected' using errcode='42501';
 end if;
 return new;
end;
$$;
revoke all on function private.protect_company_owner_membership() from public,anon,authenticated;
create trigger protect_company_owner_membership before delete or update of user_id,company_id,is_active,reports_to_user_id on public.company_members
for each row execute function private.protect_company_owner_membership();

alter table public.company_members drop constraint if exists company_members_role_check;
alter table public.company_members drop column role;
