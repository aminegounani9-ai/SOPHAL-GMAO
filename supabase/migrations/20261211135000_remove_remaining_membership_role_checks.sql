do $$
declare v_def text;v_old text;v_new text;
begin
 v_def:=pg_get_functiondef('private.can_access_product(uuid,uuid,text)'::regprocedure);
 v_old:=$old$exists(select 1 from public.company_members m where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner')$old$;
 v_new:=$new$private.iam_is_owner(_company_id,(select auth.uid()))$new$;
 if position(v_old in v_def)=0 then raise exception 'can_access_product owner check missing';end if;execute replace(v_def,v_old,v_new);

 v_def:=pg_get_functiondef('private.has_any_scope_permission(uuid,text)'::regprocedure);
 if position(v_old in v_def)=0 then raise exception 'has_any_scope_permission owner check missing';end if;execute replace(v_def,v_old,v_new);

 v_def:=pg_get_functiondef('private.iam_user_has_org_scope(uuid,uuid)'::regprocedure);
 v_old:=$old$select exists(
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner'
  )$old$;
 v_new:=$new$select private.iam_is_owner(p_company_id,(select auth.uid()))$new$;
 if position(v_old in v_def)=0 then raise exception 'iam_user_has_org_scope owner check missing';end if;execute replace(v_def,v_old,v_new);

 v_def:=pg_get_functiondef('private.iam_user_has_permission_for_node(uuid,uuid,text[],text,uuid)'::regprocedure);
 v_old:=$old$if exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active and m.role='owner') then return true; end if;$old$;
 v_new:=$new$if private.iam_is_owner(p_company_id,p_user_id) then return true; end if;$new$;
 if position(v_old in v_def)=0 then raise exception 'iam_user_has_permission_for_node owner check missing';end if;execute replace(v_def,v_old,v_new);

 v_def:=pg_get_functiondef('private.list_engineering_assigned_staff(uuid)'::regprocedure);
 v_old:=$old$exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active and cm.role='owner')$old$;
 v_new:=$new$private.iam_is_owner(p_company_id,auth.uid())$new$;
 if position(v_old in v_def)=0 then raise exception 'list_engineering_assigned_staff owner check missing';end if;execute replace(v_def,v_old,v_new);
end $$;

create or replace function private.list_company_users(p_company_id uuid)
returns table(user_id uuid,email text,role text,is_active boolean,created_at timestamptz)
language plpgsql security definer set search_path=''
as $$
declare can_view_all boolean;is_project_lead boolean;
begin
 if auth.uid() is null or not exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active) then raise exception 'Not authorized' using errcode='42501';end if;
 can_view_all:=private.iam_is_owner(p_company_id,auth.uid()) or private.iam_has_permission(p_company_id,'iam.users','view',null) or private.iam_has_permission(p_company_id,'iam.users','manage',null);
 is_project_lead:=exists(select 1 from public.iam_user_roles ur join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id where ur.company_id=p_company_id and ur.user_id=auth.uid() and r.role_key='project_responsible')
  and exists(select 1 from public.projects p where p.company_id=p_company_id and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid()));
 if not can_view_all and not is_project_lead and not exists(select 1 from public.iam_reporting_lines rl where rl.company_id=p_company_id and rl.manager_user_id=auth.uid()) then raise exception 'Not authorized' using errcode='42501';end if;
 return query
 select cm.user_id,au.email::text,coalesce(pr.role_key,'read_only')::text,cm.is_active,cm.created_at
 from public.company_members cm join auth.users au on au.id=cm.user_id
 left join lateral(select r.role_key from public.iam_user_roles ur join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id where ur.company_id=cm.company_id and ur.user_id=cm.user_id order by ur.is_primary desc,r.sort_order desc limit 1) pr on true
 where cm.company_id=p_company_id and (
  can_view_all or cm.user_id=auth.uid()
  or exists(select 1 from public.iam_reporting_lines rl where rl.company_id=p_company_id and rl.manager_user_id=auth.uid() and rl.user_id=cm.user_id)
  or (is_project_lead and exists(select 1 from public.project_team_members tm join public.projects p on p.company_id=tm.company_id and p.id=tm.project_id where tm.company_id=p_company_id and tm.user_id=cm.user_id and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())))
 ) order by cm.created_at desc;
end;
$$;

create or replace function private.list_spare_part_requesters(p_company_id uuid)
returns table(user_id uuid,email text,display_name text,role text,is_active boolean)
language plpgsql security definer set search_path=''
as $$
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then raise exception 'Accès refusé' using errcode='42501';end if;
 return query
 select cm.user_id,au.email::text,
  coalesce(nullif(trim(up.display_name),''),nullif(trim(au.raw_user_meta_data->>'full_name'),''),nullif(trim(au.raw_user_meta_data->>'name'),''),'Utilisateur')::text,
  coalesce(pr.role_key,'read_only')::text,cm.is_active
 from public.company_members cm join auth.users au on au.id=cm.user_id
 left join public.iam_user_profiles up on up.company_id=cm.company_id and up.user_id=cm.user_id
 left join lateral(select r.role_key from public.iam_user_roles ur join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id where ur.company_id=cm.company_id and ur.user_id=cm.user_id order by ur.is_primary desc,r.sort_order desc limit 1) pr on true
 where cm.company_id=p_company_id and cm.is_active and (
  cm.user_id=(select auth.uid())
  or exists(select 1 from public.spare_part_requests r where r.company_id=p_company_id and (r.requested_by=cm.user_id or r.reviewer_id=cm.user_id or r.issued_by=cm.user_id) and private.can_access_spare_request(p_company_id,r.id,'view'))
 )
 order by coalesce(nullif(trim(up.display_name),''),nullif(trim(au.raw_user_meta_data->>'full_name'),''),nullif(trim(au.raw_user_meta_data->>'name'),''),au.email);
end;
$$;

do $$
declare v_def text;v_old text;v_new text;
begin
 v_def:=pg_get_functiondef('public.create_spare_part_request(uuid,text,jsonb,text,text,text,text,text,date,text)'::regprocedure);
 v_old:=$old$for v_recipient in select user_id from public.company_members where company_id=p_company_id and is_active and role in ('owner','admin','manager','warehouse') and user_id<>auth.uid() loop$old$;
 v_new:=$new$for v_recipient in
   select distinct ur.user_id from public.iam_user_roles ur join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
   join public.company_members cm on cm.company_id=ur.company_id and cm.user_id=ur.user_id and cm.is_active
   where ur.company_id=p_company_id and r.role_key=any(array['owner','admin','manager','warehouse_manager','storekeeper']) and ur.user_id<>auth.uid()
  loop$old$;
 if position(v_old in v_def)=0 then raise exception 'create_spare_part_request recipient role block missing';end if;
 execute replace(v_def,v_old,v_new);
end $$;

do $$
declare f record;
begin
 for f in select n.nspname,p.proname,pg_get_function_identity_arguments(p.oid) args
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='private' and p.proname in ('can_manage_user_role_assignment','user_role_rank','role_rank')
 loop execute format('drop function if exists %I.%I(%s) cascade',f.nspname,f.proname,f.args);end loop;
end $$;
