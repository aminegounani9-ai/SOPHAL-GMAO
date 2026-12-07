-- Canonical wrapper: requests are scoped only by Site / Service / Unit / Equipment.
-- Legacy implementation is retained privately for transactional inserts and notifications.
alter function public.create_spare_part_issue_request(
 uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid
) rename to create_spare_part_issue_request_legacy;

create or replace function public.create_spare_part_issue_request(
 p_company_id uuid,
 p_request_number text,
 p_lines jsonb,
 p_requested_for text default null,
 p_department text default null,
 p_work_order_reference text default null,
 p_equipment_tag text default null,
 p_priority text default 'normal',
 p_required_date date default null,
 p_justification text default null,
 p_site_id uuid default null,
 p_unit_id uuid default null,
 p_service_id uuid default null,
 p_department_id uuid default null,
 p_equipment_id uuid default null,
 p_requested_for_user_id uuid default null
) returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_site_id uuid;
 v_unit_id uuid;
 v_service_id uuid;
 v_equipment_id uuid;
 v_equipment_tag text;
 v_request_id uuid;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then
   raise exception 'Accès refusé' using errcode='42501';
 end if;
 if p_department_id is not null then
   raise exception 'Les affectations Department ne sont plus utilisées. Sélectionnez un Site, Service, Unité ou Équipement.' using errcode='22023';
 end if;
 if p_requested_for_user_id is distinct from auth.uid() then
   raise exception 'Le demandeur doit être l’utilisateur connecté' using errcode='42501';
 end if;
 if p_equipment_id is not null then
   select e.id,e.site_id,e.unit_id,coalesce(e.service_id,u.service_id),e.equipment_tag
   into v_equipment_id,v_site_id,v_unit_id,v_service_id,v_equipment_tag
   from public.org_equipment e
   left join public.org_units u on u.company_id=e.company_id and u.id=e.unit_id
   where e.company_id=p_company_id and e.id=p_equipment_id and e.status='active';
   if not found then raise exception 'Équipement introuvable ou inactif'; end if;
   if p_site_id is not null and p_site_id is distinct from v_site_id then raise exception 'Site incompatible avec l’équipement'; end if;
   if p_unit_id is not null and p_unit_id is distinct from v_unit_id then raise exception 'Unité incompatible avec l’équipement'; end if;
   if p_service_id is not null and p_service_id is distinct from v_service_id then raise exception 'Service incompatible avec l’équipement'; end if;
 else
   if p_unit_id is not null then
     select u.id,u.site_id,coalesce(u.service_id,s.id)
     into v_unit_id,v_site_id,v_service_id
     from public.org_units u
     left join public.org_services s on s.company_id=u.company_id and s.id=u.service_id
     where u.company_id=p_company_id and u.id=p_unit_id and u.is_active;
     if not found then raise exception 'Unité introuvable ou inactive'; end if;
     if p_site_id is not null and p_site_id is distinct from v_site_id then raise exception 'Site incompatible avec l’unité'; end if;
     if p_service_id is not null and p_service_id is distinct from v_service_id then raise exception 'Service incompatible avec l’unité'; end if;
   else
     v_site_id:=p_site_id;
     v_service_id:=p_service_id;
     if not private.has_company_access(p_company_id,array['owner','admin']) then
       raise exception 'Sélectionnez une unité autorisée pour la demande' using errcode='42501';
     end if;
   end if;
 end if;
 if not private.can_access_spare_part_scope(p_company_id,v_site_id,v_unit_id,v_service_id,null,v_equipment_id,'create') then
   raise exception 'La demande est hors de votre affectation organisationnelle' using errcode='42501';
 end if;
 v_request_id:=public.create_spare_part_issue_request_legacy(
   p_company_id=>p_company_id,p_request_number=>p_request_number,p_lines=>p_lines,
   p_requested_for=>p_requested_for,p_department=>null,
   p_work_order_reference=>p_work_order_reference,p_equipment_tag=>v_equipment_tag,
   p_priority=>p_priority,p_required_date=>p_required_date,p_justification=>p_justification,
   p_site_id=>v_site_id,p_unit_id=>v_unit_id,p_service_id=>v_service_id,
   p_department_id=>null,p_equipment_id=>v_equipment_id,
   p_requested_for_user_id=>p_requested_for_user_id
 );
 return v_request_id;
end
$function$;

revoke all on function public.create_spare_part_issue_request_legacy(
 uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid
) from public,anon,authenticated;
revoke all on function public.create_spare_part_issue_request(
 uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid
) from public,anon;
grant execute on function public.create_spare_part_issue_request(
 uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid
) to authenticated;
