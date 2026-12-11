-- Enforce exactly one IAM role row per user in a company.
-- Existing production audit confirmed 124 memberships, 124 role rows, and no duplicates.
create unique index if not exists iam_user_roles_one_role_per_user_idx
  on public.iam_user_roles(company_id,user_id);

create or replace function public.iam_set_primary_role(
  p_company_id uuid,
  p_user_id uuid,
  p_role_id uuid
)
returns void
language plpgsql
security definer
set search_path=''
as $$
declare
  actor uuid:=auth.uid();
  v_role_key text;
begin
  if actor is null then
    raise exception 'Authentification requise' using errcode='42501';
  end if;

  if not private.iam_has_permission(p_company_id,'iam.users','assign',null)
     and not private.iam_has_permission(p_company_id,'iam.roles','manage',null) then
    raise exception 'Permission IAM users.assign requise' using errcode='42501';
  end if;

  if not exists(
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=p_user_id
  ) then
    raise exception 'Utilisateur introuvable';
  end if;

  if private.iam_is_owner(p_company_id,p_user_id) then
    raise exception 'Le compte Owner est protégé' using errcode='42501';
  end if;

  select role_key into v_role_key
  from public.iam_roles
  where company_id=p_company_id and id=p_role_id and is_active;

  if v_role_key is null or v_role_key='owner' then
    raise exception 'Rôle introuvable ou non attribuable';
  end if;

  -- A user has one role only: remove the previous role before assigning the new one.
  delete from public.iam_user_roles
  where company_id=p_company_id and user_id=p_user_id and role_id<>p_role_id;

  insert into public.iam_user_roles(company_id,user_id,role_id,is_primary,assigned_by)
  values(p_company_id,p_user_id,p_role_id,true,actor)
  on conflict(company_id,user_id) do update
    set role_id=excluded.role_id,is_primary=true,assigned_by=actor;
end;
$$;

revoke all on function public.iam_set_primary_role(uuid,uuid,uuid) from public,anon;
grant execute on function public.iam_set_primary_role(uuid,uuid,uuid) to authenticated,service_role;
