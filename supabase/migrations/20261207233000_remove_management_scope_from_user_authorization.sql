-- Remove company-wide Management as a user data-scope level.
-- Organization Management records remain for structuring Sites and Services.
create or replace function private.has_scope_assignment(
  _company_id uuid,_permission text,_management_id uuid,_site_id uuid,_service_id uuid,
  _department_id uuid,_unit_id uuid,_equipment_id uuid,_warehouse_id uuid
) returns boolean
language sql stable security definer set search_path to ''
as $function$
  select private.has_company_access(_company_id)
    and (
      private.has_company_access(_company_id,array['owner','admin'])
      or exists (
        select 1 from public.user_scope_assignments a
        where a.company_id=_company_id and a.user_id=(select auth.uid())
          and case _permission
            when 'view' then a.can_view when 'create' then a.can_create
            when 'edit' then a.can_edit when 'delete' then a.can_delete
            when 'approve' then a.can_approve when 'issue' then a.can_issue
            when 'receive' then a.can_receive when 'transfer' then a.can_transfer
            when 'inventory' then a.can_inventory else false end
          and (
            (a.scope_type='site' and a.scope_id=_site_id)
            or (a.scope_type='service' and a.scope_id=_service_id)
            or (a.scope_type='unit' and a.scope_id=_unit_id)
            or (a.scope_type='equipment' and a.scope_id=_equipment_id)
            or (a.scope_type='warehouse' and a.scope_id=_warehouse_id)
          )
      )
    );
$function$;
