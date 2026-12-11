-- Move legacy reports_to_user_id data into the central IAM activity history,
-- reset the old relationship, and retire the duplicated membership column.
-- The pre-IAM company_members snapshot is the source of record for the original values.

drop trigger if exists protect_company_owner_membership on public.company_members;

create or replace function private.protect_company_owner_membership()
returns trigger
language plpgsql
security definer
set search_path to ''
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
  ) then
    raise exception 'Owner identity and membership are protected' using errcode='42501';
  end if;
  return new;
end;
$$;

do $$
declare
  c uuid := '496c6d2b-df22-4859-af96-48196b0a39c3';
  old_count bigint;
  snapshot_count bigint;
begin
  select count(*) into old_count
  from public.company_members
  where company_id=c and reports_to_user_id is not null;

  select count(*) into snapshot_count
  from private.sophal_gmao_v2_pre_iam_20261211_company_members
  where company_id=c;

  if snapshot_count<>(select count(*) from public.company_members where company_id=c) then
    raise exception 'Company membership snapshot does not match current membership; aborting legacy reporting reset.';
  end if;

  if exists(select 1 from public.iam_reporting_lines where company_id=c) then
    raise exception 'New IAM reporting lines already exist; manual reconciliation is required.';
  end if;

  insert into public.iam_activity_history
    (company_id,actor_user_id,subject_user_id,personnel_id,org_node_id,entity_type,entity_id,action_key,before_data,after_data,reason)
  select
    cm.company_id,null,cm.user_id,null,null,'legacy_reporting_assignment',cm.user_id,'reset',
    jsonb_build_object('reports_to_user_id',cm.reports_to_user_id),
    jsonb_build_object('manager_user_id',null,'manager_personnel_id',null),
    'Anciennes affectations hiérarchiques réinitialisées lors de la reconstruction IAM V2, selon la demande. Valeur originale conservée dans la sauvegarde pré-migration.'
  from public.company_members cm
  where cm.company_id=c and cm.reports_to_user_id is not null;

  if old_count<> (select count(*) from public.iam_activity_history where company_id=c and entity_type='legacy_reporting_assignment' and action_key='reset') then
    raise exception 'Legacy reporting reset history verification failed.';
  end if;
end;
$$;

alter table public.company_members drop column if exists reports_to_user_id;

create trigger protect_company_owner_membership
before update or delete on public.company_members
for each row execute function private.protect_company_owner_membership();

-- Regression test: the active Owner membership remains protected.
do $$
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
  if owner_id is null then raise exception 'Active Owner not found after reporting-line migration.'; end if;
  begin
    update public.company_members set is_active=false where company_id=c and user_id=owner_id;
    raise exception 'Owner membership protection test failed.';
  exception when insufficient_privilege then
    null;
  end;
  if not exists(select 1 from public.company_members where company_id=c and user_id=owner_id and is_active) then
    raise exception 'Owner membership was not preserved.';
  end if;
end;
$$;
