-- Optimize repeated RLS membership checks without changing authorization semantics.
-- The previous helpers called has_company_access multiple times for every visible row.
create or replace function private.has_scope_assignment(
  _company_id uuid,
  _permission text,
  _management_id uuid,
  _site_id uuid,
  _service_id uuid,
  _department_id uuid,
  _unit_id uuid,
  _equipment_id uuid,
  _warehouse_id uuid
)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select exists (
    select 1
    from public.company_members m
    where m.company_id = _company_id
      and m.user_id = (select auth.uid())
      and m.is_active
      and (
        m.role = any (array['owner','admin']::text[])
        or exists (
          select 1
          from public.user_scope_assignments a
          where a.company_id = _company_id
            and a.user_id = (select auth.uid())
            and case _permission
              when 'view' then a.can_view
              when 'create' then a.can_create
              when 'edit' then a.can_edit
              when 'delete' then a.can_delete
              when 'approve' then a.can_approve
              when 'issue' then a.can_issue
              when 'receive' then a.can_receive
              when 'transfer' then a.can_transfer
              when 'inventory' then a.can_inventory
              else false
            end
            and (
              (a.scope_type = 'site' and a.scope_id = _site_id)
              or (a.scope_type = 'service' and a.scope_id = _service_id)
              or (a.scope_type = 'unit' and a.scope_id = _unit_id)
              or (a.scope_type = 'equipment' and a.scope_id = _equipment_id)
              or (a.scope_type = 'warehouse' and a.scope_id = _warehouse_id)
            )
        )
      )
  );
$function$;

create or replace function private.has_module_permission(
  _company_id uuid,
  _module_keys text[],
  _permission text
)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select exists (
    select 1
    from public.company_members m
    where m.company_id = _company_id
      and m.user_id = (select auth.uid())
      and m.is_active
      and (
        m.role = any (array['owner','admin']::text[])
        or (_permission = 'approve' and m.role = any (array['director','manager','supervisor']::text[]))
        or (_permission = 'issue' and m.role = 'warehouse')
        or (
          _permission not in ('issue','approve')
          and exists (
            select 1
            from public.user_module_permissions p
            where p.company_id = _company_id
              and p.user_id = (select auth.uid())
              and p.module_key = any (_module_keys)
              and case _permission
                when 'view' then p.can_view
                when 'create' then p.can_create
                when 'edit' then p.can_edit
                when 'delete' then p.can_delete
                when 'receive' then p.can_receive
                when 'transfer' then p.can_transfer
                when 'inventory' then p.can_inventory
                else false
              end
          )
        )
      )
  );
$function$;
