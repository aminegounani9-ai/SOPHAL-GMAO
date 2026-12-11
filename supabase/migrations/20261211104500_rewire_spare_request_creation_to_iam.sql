create or replace function private.can_access_engineering_unit_label(_company_id uuid,_unit_label text,_permission text default 'view')
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.iam_org_nodes n
  where n.company_id=_company_id and n.node_type in ('unit','service','site','department','direction')
   and (upper(regexp_replace(coalesce(n.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(coalesce(_unit_label,''),'[^A-Z0-9]','','g'))
     or upper(regexp_replace(coalesce(n.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(coalesce(_unit_label,''),'[^A-Z0-9]','','g')))
   and private.iam_user_has_org_scope(_company_id,n.id)
 )
$$;

do $$
declare
 v_def text;
 v_start integer;
 v_end integer;
 v_new text := $new$
  FOR v_recipient IN
    SELECT DISTINCT cm.user_id
    FROM public.company_members cm
    WHERE cm.company_id=p_company_id
      AND cm.is_active
      AND cm.user_id<>auth.uid()
      AND private.iam_user_has_org_scope_for_user(p_company_id,cm.user_id,coalesce(p_unit_id,p_service_id,p_department_id,p_site_id))
      AND private.iam_user_has_permission_for_node(p_company_id,cm.user_id,ARRAY['requests','spareParts','engRequests'],'approve',coalesce(p_unit_id,p_service_id,p_department_id,p_site_id))
  LOOP
$new$;
begin
 v_def:=pg_get_functiondef('public.create_spare_part_issue_request_legacy(uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid)'::regprocedure);
 if position('org_node_id,site_node_id' in v_def)=0 then
  v_def:=replace(v_def,
   'site_id,unit_id,service_id,department_id,equipment_id' || chr(10) || '  )',
   'site_id,unit_id,service_id,department_id,equipment_id,org_node_id,site_node_id' || chr(10) || '  )');
  v_def:=replace(v_def,
   'p_site_id,p_unit_id,p_service_id,p_department_id,p_equipment_id' || chr(10) || '  )',
   'p_site_id,p_unit_id,p_service_id,p_department_id,p_equipment_id,coalesce(p_unit_id,p_service_id,p_department_id,p_site_id),p_site_id' || chr(10) || '  )');
 end if;
 v_start:=strpos(v_def,'  FOR v_recipient IN');
 v_end:=v_start+strpos(substring(v_def from v_start),'  LOOP')-1;
 if v_start=0 or v_end=0 then raise exception 'Could not locate legacy notification recipient loop'; end if;
 v_def:=substring(v_def from 1 for v_start-1)||v_new||substring(v_def from v_end+length('  LOOP'));
 execute v_def;
end $$;
