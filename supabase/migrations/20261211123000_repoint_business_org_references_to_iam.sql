create or replace function private.sync_business_org_node_refs()
returns trigger language plpgsql security definer set search_path=''
as $$
declare
 d jsonb:=to_jsonb(new);old_d jsonb;v_company uuid;v_node_id uuid;v_site_id uuid;v_management_id uuid;v_department_id uuid;v_service_id uuid;v_unit_id uuid;v_team_id uuid;v_type text;v_actual text;v_field text;v_expected text;v_force boolean:=true;
begin
 v_company:=(d->>'company_id')::uuid;
 if tg_op='UPDATE' then
  old_d:=to_jsonb(old);
  v_force:=(d->>'org_node_id') is distinct from (old_d->>'org_node_id')
   or (d->>'management_id') is distinct from (old_d->>'management_id')
   or (d->>'site_id') is distinct from (old_d->>'site_id')
   or (d->>'department_id') is distinct from (old_d->>'department_id')
   or (d->>'service_id') is distinct from (old_d->>'service_id')
   or (d->>'unit_id') is distinct from (old_d->>'unit_id')
   or (d->>'site_node_id') is distinct from (old_d->>'site_node_id');
 end if;
 if tg_op='UPDATE' and (d->>'org_node_id') is not distinct from (old_d->>'org_node_id') and (
   (d->>'management_id') is distinct from (old_d->>'management_id') or
   (d->>'site_id') is distinct from (old_d->>'site_id') or
   (d->>'department_id') is distinct from (old_d->>'department_id') or
   (d->>'service_id') is distinct from (old_d->>'service_id') or
   (d->>'unit_id') is distinct from (old_d->>'unit_id')
 ) then
  v_node_id:=coalesce(nullif(d->>'team_id','')::uuid,nullif(d->>'unit_id','')::uuid,nullif(d->>'service_id','')::uuid,nullif(d->>'department_id','')::uuid,nullif(d->>'management_id','')::uuid,nullif(d->>'site_id','')::uuid);
 else
  v_node_id:=coalesce(nullif(d->>'org_node_id','')::uuid,nullif(d->>'team_id','')::uuid,nullif(d->>'unit_id','')::uuid,nullif(d->>'service_id','')::uuid,nullif(d->>'department_id','')::uuid,nullif(d->>'management_id','')::uuid,nullif(d->>'site_id','')::uuid);
 end if;
 if not v_force and v_node_id is null then return new; end if;
 if v_node_id is null then
  d:=jsonb_set(d,'{org_node_id}','null'::jsonb,true);
  new:=jsonb_populate_record(new,d);return new;
 end if;
 select n.node_type into v_type from public.iam_org_nodes n where n.company_id=v_company and n.id=v_node_id;
 if v_type is null then raise exception 'Référence organisationnelle inconnue pour %',tg_table_name using errcode='23503'; end if;

 with recursive path(id,node_type,parent_id,location_node_id,depth) as (
  select n.id,n.node_type,n.parent_id,n.location_node_id,0 from public.iam_org_nodes n where n.company_id=v_company and n.id=v_node_id
  union all
  select n.id,n.node_type,n.parent_id,n.location_node_id,p.depth+1 from public.iam_org_nodes n join path p on n.id=p.parent_id where n.company_id=v_company
 ), site_ref as (
  select coalesce((select p.id from path p where p.node_type='site' order by p.depth limit 1),
    (select p.location_node_id from path p where p.location_node_id is not null order by p.depth limit 1)) id
 ), site_path(id,node_type,parent_id,depth) as (
  select n.id,n.node_type,n.parent_id,0 from public.iam_org_nodes n,site_ref s where n.company_id=v_company and n.id=s.id
  union all
  select n.id,n.node_type,n.parent_id,sp.depth+1 from public.iam_org_nodes n join site_path sp on n.id=sp.parent_id where n.company_id=v_company
 ), combined as (
  select id,node_type,depth from path
  union all select id,node_type,depth+100 from site_path
 )
 select
  (select id from combined where node_type='site' order by depth limit 1),
  (select id from combined where node_type='direction' order by depth limit 1),
  (select id from combined where node_type='department' order by depth limit 1),
  (select id from combined where node_type='service' order by depth limit 1),
  (select id from combined where node_type='unit' order by depth limit 1),
  (select id from combined where node_type='team' order by depth limit 1)
 into v_site_id,v_management_id,v_department_id,v_service_id,v_unit_id,v_team_id;

 d:=d||jsonb_build_object('org_node_id',v_node_id);
 if d ? 'management_id' then d:=jsonb_set(d,'{management_id}',coalesce(to_jsonb(v_management_id),'null'::jsonb),true); end if;
 if d ? 'site_id' then d:=jsonb_set(d,'{site_id}',coalesce(to_jsonb(v_site_id),'null'::jsonb),true); end if;
 if d ? 'site_node_id' then d:=jsonb_set(d,'{site_node_id}',coalesce(to_jsonb(v_site_id),'null'::jsonb),true); end if;
 if d ? 'department_id' then d:=jsonb_set(d,'{department_id}',coalesce(to_jsonb(v_department_id),'null'::jsonb),true); end if;
 if d ? 'service_id' then d:=jsonb_set(d,'{service_id}',coalesce(to_jsonb(v_service_id),'null'::jsonb),true); end if;
 if d ? 'unit_id' then d:=jsonb_set(d,'{unit_id}',coalesce(to_jsonb(v_unit_id),'null'::jsonb),true); end if;
 if d ? 'team_id' then d:=jsonb_set(d,'{team_id}',coalesce(to_jsonb(v_team_id),'null'::jsonb),true); end if;

 for v_field,v_expected in select * from (values
  ('management_id','direction'),('site_id','site'),('site_node_id','site'),
  ('department_id','department'),('service_id','service'),('unit_id','unit'),('team_id','team')
 ) x(field,node_type)
 loop
  if d ? v_field and nullif(d->>v_field,'') is not null then
   select n.node_type into v_actual from public.iam_org_nodes n where n.company_id=v_company and n.id=(d->>v_field)::uuid;
   if v_actual is distinct from v_expected then raise exception 'Type de nœud incorrect pour %.% (attendu %, reçu %)',tg_table_name,v_field,v_expected,coalesce(v_actual,'introuvable') using errcode='23503'; end if;
  end if;
 end loop;
 new:=jsonb_populate_record(new,d);
 return new;
end;
$$;
revoke all on function private.sync_business_org_node_refs() from public,anon,authenticated;
grant execute on function private.sync_business_org_node_refs() to service_role;

-- Drop only business-record foreign keys pointing to the retired org_* catalog tables.
do $$
declare c record;
begin
 for c in
  select conrelid::regclass tbl,conname
  from pg_constraint
  where contype='f'
   and confrelid in ('public.org_managements'::regclass,'public.org_sites'::regclass,'public.org_departments'::regclass,'public.org_services'::regclass,'public.org_units'::regclass)
   and conrelid in ('public.org_equipment'::regclass,'public.projects'::regclass,'public.spare_part_details'::regclass,'public.spare_part_requests'::regclass,'public.warehouses'::regclass,'public.spare_part_equipment_compatibility'::regclass,'public.spare_part_unit_assignments'::regclass,'public.warehouse_unit_assignments'::regclass,'public.warehouse_service_assignments'::regclass)
 loop execute format('alter table %s drop constraint %I',c.tbl,c.conname); end loop;
end $$;

alter table public.org_equipment add constraint org_equipment_iam_site_fk foreign key(company_id,site_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.org_equipment add constraint org_equipment_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.org_equipment add constraint org_equipment_iam_service_fk foreign key(company_id,service_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.org_equipment add constraint org_equipment_iam_department_fk foreign key(company_id,department_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.projects add constraint projects_iam_management_fk foreign key(company_id,management_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.projects add constraint projects_iam_site_fk foreign key(company_id,site_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.projects add constraint projects_iam_department_fk foreign key(company_id,department_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.projects add constraint projects_iam_service_fk foreign key(company_id,service_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.projects add constraint projects_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.spare_part_details add constraint spare_details_iam_site_fk foreign key(company_id,site_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_details add constraint spare_details_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_details add constraint spare_details_iam_service_fk foreign key(company_id,service_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_details add constraint spare_details_iam_department_fk foreign key(company_id,department_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.spare_part_requests add constraint spare_requests_iam_site_fk foreign key(company_id,site_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_requests add constraint spare_requests_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_requests add constraint spare_requests_iam_service_fk foreign key(company_id,service_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_requests add constraint spare_requests_iam_department_fk foreign key(company_id,department_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.warehouses add constraint warehouses_iam_site_fk foreign key(company_id,site_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.warehouses add constraint warehouses_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.warehouses add constraint warehouses_iam_service_fk foreign key(company_id,service_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.warehouses add constraint warehouses_iam_department_fk foreign key(company_id,department_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.spare_part_equipment_compatibility add constraint spare_compat_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_unit_assignments add constraint spare_unit_assign_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.warehouse_unit_assignments add constraint wh_unit_assign_iam_unit_fk foreign key(company_id,unit_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.warehouse_service_assignments add constraint wh_service_assign_iam_service_fk foreign key(company_id,service_id) references public.iam_org_nodes(company_id,id) on delete restrict;

-- Keep the old ID columns temporarily as compatibility fields, but bind them to the new canonical node registry.
create trigger sync_iam_org_node_refs before insert or update of org_node_id,site_id,site_node_id,department_id,service_id,unit_id on public.org_equipment for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,management_id,site_id,department_id,service_id,unit_id,site_node_id on public.projects for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,site_id,department_id,service_id,unit_id,site_node_id on public.spare_part_details for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,site_id,department_id,service_id,unit_id,site_node_id on public.spare_part_requests for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,site_id,department_id,service_id,unit_id,site_node_id on public.warehouses for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,unit_id on public.spare_part_equipment_compatibility for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,unit_id on public.spare_part_unit_assignments for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,unit_id on public.warehouse_unit_assignments for each row execute function private.sync_business_org_node_refs();
create trigger sync_iam_org_node_refs before insert or update of org_node_id,service_id on public.warehouse_service_assignments for each row execute function private.sync_business_org_node_refs();
