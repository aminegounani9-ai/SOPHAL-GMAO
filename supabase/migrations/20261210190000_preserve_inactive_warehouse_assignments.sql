-- Preserve warehouse assignments for inactive employees; active membership is still required by access checks.
create or replace function public.save_warehouse_configuration(
 p_company_id uuid,p_warehouse_id uuid,
 p_service_ids uuid[] default '{}'::uuid[],
 p_unit_ids uuid[] default '{}'::uuid[],
 p_user_ids uuid[] default '{}'::uuid[]
)
returns void
language plpgsql security definer set search_path=''
as $function$
begin
 if not private.has_company_access(p_company_id,array['owner','admin']) then
  raise exception 'Accès administrateur requis pour configurer un entrepôt';
 end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id) then
  raise exception 'Entrepôt introuvable';
 end if;
 if exists(select 1 from unnest(coalesce(p_service_ids,'{}'::uuid[])) x(id)
   where not exists(select 1 from public.org_services s where s.id=x.id and s.company_id=p_company_id)) then
  raise exception 'Service invalide pour cette société';
 end if;
 if exists(select 1 from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x(id)
   where not exists(select 1 from public.org_units u where u.id=x.id and u.company_id=p_company_id)) then
  raise exception 'Unité invalide pour cette société';
 end if;
 if exists(select 1 from unnest(coalesce(p_user_ids,'{}'::uuid[])) x(id)
   where not exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=x.id )) then
  raise exception 'Utilisateur invalide pour cette société';
 end if;

 delete from public.warehouse_service_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_service_assignments(company_id,warehouse_id,service_id)
  select p_company_id,p_warehouse_id,x from unnest(coalesce(p_service_ids,'{}'::uuid[])) x;

 delete from public.warehouse_unit_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_unit_assignments(company_id,warehouse_id,unit_id)
  select p_company_id,p_warehouse_id,x from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x;

 delete from public.user_scope_assignments
 where company_id=p_company_id and scope_type='warehouse' and scope_id=p_warehouse_id
  and not (user_id=any(coalesce(p_user_ids,'{}'::uuid[])));

 insert into public.user_scope_assignments(company_id,user_id,scope_type,scope_id,can_view,can_issue)
 select p_company_id,cm.user_id,'warehouse',p_warehouse_id,true,
  (cm.role=any(array['warehouse','warehouse_manager','storekeeper','stock_controller']::text[])
   or exists(select 1 from public.user_role_assignments r
    where r.company_id=cm.company_id and r.user_id=cm.user_id
     and r.role_key=any(array['warehouse','warehouse_manager','storekeeper','stock_controller']::text[])))
 from public.company_members cm
 where cm.company_id=p_company_id and cm.user_id=any(coalesce(p_user_ids,'{}'::uuid[])) and cm.is_active
 on conflict(company_id,user_id,scope_type,scope_id) do update
 set can_view=true;

 delete from public.warehouse_user_access where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_user_access(company_id,warehouse_id,user_id,can_view,can_issue)
 select p_company_id,p_warehouse_id,a.user_id,a.can_view,a.can_issue
 from public.user_scope_assignments a
 where a.company_id=p_company_id and a.scope_type='warehouse' and a.scope_id=p_warehouse_id
  and a.user_id=any(coalesce(p_user_ids,'{}'::uuid[]));
end;
$function$;
