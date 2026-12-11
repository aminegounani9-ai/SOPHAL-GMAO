create or replace function public.iam_set_primary_role(p_company_id uuid,p_user_id uuid,p_role_id uuid)
returns void
language plpgsql
security definer
set search_path=''
as $$
declare actor uuid:=auth.uid(); v_role_key text; v_legacy_role text;
begin
 if actor is null then raise exception 'Authentification requise' using errcode='42501'; end if;
 if not private.iam_has_permission(p_company_id,'iam.users','assign',null)
    and not private.iam_has_permission(p_company_id,'iam.roles','manage',null) then
  raise exception 'Permission IAM users.assign requise' using errcode='42501';
 end if;
 if not exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id) then raise exception 'Utilisateur introuvable'; end if;
 if exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id and m.role='owner') then
  raise exception 'Le compte Owner est protégé' using errcode='42501';
 end if;
 select role_key into v_role_key from public.iam_roles where company_id=p_company_id and id=p_role_id and is_active;
 if v_role_key is null or v_role_key='owner' then raise exception 'Rôle introuvable ou non attribuable'; end if;
 update public.iam_user_roles set is_primary=false where company_id=p_company_id and user_id=p_user_id and is_primary;
 insert into public.iam_user_roles(company_id,user_id,role_id,is_primary,assigned_by)
 values(p_company_id,p_user_id,p_role_id,true,actor)
 on conflict(company_id,user_id,role_id) do update set is_primary=true,assigned_by=actor;
 v_legacy_role:=case
  when v_role_key in ('admin','director','manager','supervisor','shift_leader','project_responsible','warehouse','sales','viewer','staff','technician','warehouse_manager','storekeeper','helper','civil_work_technician','maintenance_planner','reliability_engineer','stock_controller','procurement_officer','quality_officer','production_supervisor','viewer_auditor','document_controller') then v_role_key
  when v_role_key='read_only' then 'viewer'
  else 'staff'
 end;
 update public.company_members set role=v_legacy_role where company_id=p_company_id and user_id=p_user_id;
 delete from public.user_role_assignments where company_id=p_company_id and user_id=p_user_id;
 if exists(select 1 from public.user_role_catalog where role_key=v_legacy_role) then
  insert into public.user_role_assignments(company_id,user_id,role_key,is_primary,assigned_by)
  values(p_company_id,p_user_id,v_legacy_role,true,actor);
 end if;
end;
$$;
revoke all on function public.iam_set_primary_role(uuid,uuid,uuid) from public,anon;
grant execute on function public.iam_set_primary_role(uuid,uuid,uuid) to authenticated,service_role;
