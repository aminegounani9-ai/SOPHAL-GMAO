-- Move the existing HR competency and Engineering resource foreign keys to the canonical Personnel table.
-- IDs were preserved during the data migration, so no dependent row needs rewriting.
alter table public.effectif_competency_assessments
  drop constraint effectif_competency_assessments_effectif_fk;
alter table public.effectif_competency_assessments
  add constraint effectif_competency_assessments_iam_personnel_fk
  foreign key (company_id,effectif_id) references public.iam_personnel(company_id,id) on delete restrict;

alter table public.effectif_development_records
  drop constraint effectif_development_records_effectif_fk;
alter table public.effectif_development_records
  add constraint effectif_development_records_iam_personnel_fk
  foreign key (company_id,effectif_id) references public.iam_personnel(company_id,id) on delete restrict;

alter table public.engineering_employee_unavailability
  drop constraint engineering_employee_unavailability_employee_id_fkey;
alter table public.engineering_employee_unavailability
  add constraint engineering_employee_unavailability_iam_personnel_fk
  foreign key (employee_id) references public.iam_personnel(id) on delete restrict;

alter table public.engineering_pm_resource_assignments
  drop constraint engineering_pm_resource_assignments_employee_id_fkey;
alter table public.engineering_pm_resource_assignments
  add constraint engineering_pm_resource_assignments_iam_personnel_fk
  foreign key (employee_id) references public.iam_personnel(id) on delete restrict;

-- Record the authenticated actor from trusted service workflows when auth.uid() is not present in the DB session.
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
  v_actor := coalesce(v_actor,nullif(row_data->>'created_by','')::uuid,nullif(row_data->>'assigned_by','')::uuid,nullif(row_data->>'linked_by','')::uuid,nullif(row_data->>'granted_by','')::uuid);
  v_entity_id := coalesce(nullif(row_data->>'id','')::uuid,nullif(row_data->>'user_id','')::uuid);
  v_subject_user := nullif(row_data->>'user_id','')::uuid;
  v_personnel_id := nullif(row_data->>'personnel_id','')::uuid;
  v_org_node_id := nullif(row_data->>'org_node_id','')::uuid;
  v_reason := coalesce(nullif(row_data->>'reason',''),nullif(row_data->>'notes',''),nullif(row_data->>'description',''));
  if tg_table_name='iam_personnel' then v_entity_type:='personnel';v_personnel_id:=null;v_entity_id:=(row_data->>'id')::uuid;
  elsif tg_table_name='iam_org_nodes' then v_entity_type:='organization_node';v_org_node_id:=null;v_entity_id:=(row_data->>'id')::uuid;
  elsif tg_table_name='iam_user_profiles' then v_entity_type:='user_profile';
  elsif tg_table_name='iam_user_personnel_links' then v_entity_type:='user_personnel_link';
  elsif tg_table_name='iam_user_roles' then v_entity_type:='user_role';
  elsif tg_table_name='iam_role_permissions' then v_entity_type:='role_permission';
  elsif tg_table_name='iam_user_permissions' then v_entity_type:='user_permission';
  elsif tg_table_name='iam_assignments' then v_entity_type:='organization_assignment';
  elsif tg_table_name='iam_reporting_lines' then v_entity_type:='reporting_line';
  elsif tg_table_name='iam_roles' then v_entity_type:='role';
  end if;
  insert into public.iam_activity_history
    (company_id,actor_user_id,subject_user_id,personnel_id,org_node_id,entity_type,entity_id,action_key,before_data,after_data,reason)
  values (v_company_id,v_actor,v_subject_user,v_personnel_id,v_org_node_id,v_entity_type,v_entity_id,lower(tg_op),old_row,new_row,v_reason);
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function private.capture_iam_activity_history() from public,anon,authenticated;
