-- Enforce that scoped IAM grants require a matching active organization assignment.
create or replace function private.iam_has_permission(
  p_company_id uuid,
  p_module_key text,
  p_action_key text,
  p_node_id uuid default null
)
returns boolean
language plpgsql
stable
security definer
set search_path = pg_catalog, public, private
as $$
declare actor uuid := auth.uid();
begin
  if actor is null then return false; end if;
  if exists (
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=actor and m.is_active and m.role='owner'
  ) then return true; end if;
  if not exists (
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=actor and m.is_active
  ) then return false; end if;

  -- Explicit user denial has precedence over role grants.
  if exists (
    select 1 from public.iam_user_permissions up
    where up.company_id=p_company_id and up.user_id=actor
      and up.module_key=p_module_key and up.action_key=p_action_key and not up.is_allowed
      and (
        up.org_node_id is null
        or (p_node_id is not null and exists (
          with recursive target_ancestors(id,parent_id) as (
            select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
            union all
            select n.id,n.parent_id from public.iam_org_nodes n join target_ancestors a on n.id=a.parent_id
            where n.company_id=p_company_id
          )
          select 1 from target_ancestors ta where ta.id=up.org_node_id
        ))
      )
  ) then return false; end if;

  return exists (
    select 1
    from public.iam_user_permissions up
    where up.company_id=p_company_id and up.user_id=actor and up.is_allowed
      and up.module_key=p_module_key and up.action_key=p_action_key
      and (
        up.org_node_id is null
        or (
          p_node_id is not null
          and exists (
            with recursive target_ancestors(id,parent_id) as (
              select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
              union all
              select n.id,n.parent_id from public.iam_org_nodes n join target_ancestors a on n.id=a.parent_id
              where n.company_id=p_company_id
            )
            select 1
            from target_ancestors ta
            join public.iam_assignments a
              on a.company_id=p_company_id and a.user_id=actor and a.org_node_id=ta.id
             and a.is_active and (a.valid_until is null or a.valid_until>=current_date)
            where exists (
              with recursive assignment_ancestors(id,parent_id) as (
                select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=a.org_node_id
                union all
                select n.id,n.parent_id from public.iam_org_nodes n join assignment_ancestors aa on n.id=aa.parent_id
                where n.company_id=p_company_id
              )
              select 1 from assignment_ancestors aa where aa.id=up.org_node_id
            )
          )
        )
      )
    union all
    select 1
    from public.iam_user_roles ur
    join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
    where ur.company_id=p_company_id and ur.user_id=actor
      and rp.module_key=p_module_key and rp.action_key=p_action_key and rp.is_allowed
      and (
        rp.org_node_id is null
        or (
          p_node_id is not null
          and exists (
            with recursive target_ancestors(id,parent_id) as (
              select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
              union all
              select n.id,n.parent_id from public.iam_org_nodes n join target_ancestors a on n.id=a.parent_id
              where n.company_id=p_company_id
            )
            select 1
            from target_ancestors ta
            join public.iam_assignments a
              on a.company_id=p_company_id and a.user_id=actor and a.org_node_id=ta.id
             and a.is_active and (a.valid_until is null or a.valid_until>=current_date)
            where exists (
              with recursive assignment_ancestors(id,parent_id) as (
                select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=a.org_node_id
                union all
                select n.id,n.parent_id from public.iam_org_nodes n join assignment_ancestors aa on n.id=aa.parent_id
                where n.company_id=p_company_id
              )
              select 1 from assignment_ancestors aa where aa.id=rp.org_node_id
            )
          )
        )
      )
  );
end;
$$;
revoke all on function private.iam_has_permission(uuid,text,text,uuid) from public,anon;
grant execute on function private.iam_has_permission(uuid,text,text,uuid) to authenticated,service_role;

-- Append-only audit history for all central IAM and organization changes.
create or replace function private.capture_iam_activity_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
declare
  old_row jsonb;
  new_row jsonb;
  row_data jsonb;
  v_company_id uuid;
  v_entity_id uuid;
  v_actor uuid := auth.uid();
  v_subject_user uuid;
  v_personnel_id uuid;
  v_org_node_id uuid;
  v_entity_type text := tg_table_name;
  v_reason text;
begin
  if tg_op <> 'INSERT' then old_row := to_jsonb(old); end if;
  if tg_op <> 'DELETE' then new_row := to_jsonb(new); end if;
  row_data := coalesce(new_row,old_row);
  v_company_id := nullif(row_data->>'company_id','')::uuid;
  v_entity_id := coalesce(nullif(row_data->>'id','')::uuid,nullif(row_data->>'user_id','')::uuid);
  v_subject_user := nullif(row_data->>'user_id','')::uuid;
  v_personnel_id := nullif(row_data->>'personnel_id','')::uuid;
  v_org_node_id := nullif(row_data->>'org_node_id','')::uuid;
  v_reason := coalesce(nullif(row_data->>'reason',''),nullif(row_data->>'notes',''),nullif(row_data->>'description',''));

  if tg_table_name='iam_personnel' then
    v_entity_type := 'personnel';
    v_personnel_id := null;
    v_entity_id := (row_data->>'id')::uuid;
  elsif tg_table_name='iam_org_nodes' then
    v_entity_type := 'organization_node';
    v_org_node_id := null;
    v_entity_id := (row_data->>'id')::uuid;
  elsif tg_table_name='iam_user_profiles' then
    v_entity_type := 'user_profile';
  elsif tg_table_name='iam_user_personnel_links' then
    v_entity_type := 'user_personnel_link';
  elsif tg_table_name='iam_user_roles' then
    v_entity_type := 'user_role';
  elsif tg_table_name='iam_role_permissions' then
    v_entity_type := 'role_permission';
  elsif tg_table_name='iam_user_permissions' then
    v_entity_type := 'user_permission';
  elsif tg_table_name='iam_assignments' then
    v_entity_type := 'organization_assignment';
  elsif tg_table_name='iam_reporting_lines' then
    v_entity_type := 'reporting_line';
  elsif tg_table_name='iam_roles' then
    v_entity_type := 'role';
  end if;

  insert into public.iam_activity_history
    (company_id,actor_user_id,subject_user_id,personnel_id,org_node_id,entity_type,entity_id,action_key,before_data,after_data,reason)
  values
    (v_company_id,v_actor,v_subject_user,v_personnel_id,v_org_node_id,v_entity_type,v_entity_id,
     lower(tg_op),old_row,new_row,v_reason);

  if tg_op='DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function private.capture_iam_activity_history() from public,anon,authenticated;

create trigger iam_audit_user_profiles after insert or update or delete on public.iam_user_profiles
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_personnel after insert or update or delete on public.iam_personnel
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_user_personnel_links after insert or update or delete on public.iam_user_personnel_links
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_org_nodes after insert or update or delete on public.iam_org_nodes
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_roles after insert or update or delete on public.iam_roles
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_user_roles after insert or update or delete on public.iam_user_roles
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_role_permissions after insert or update or delete on public.iam_role_permissions
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_user_permissions after insert or update or delete on public.iam_user_permissions
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_assignments after insert or update or delete on public.iam_assignments
for each row execute function private.capture_iam_activity_history();
create trigger iam_audit_reporting_lines after insert or update or delete on public.iam_reporting_lines
for each row execute function private.capture_iam_activity_history();
