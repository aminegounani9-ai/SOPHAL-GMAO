-- Restore full Engineering read access for company owners and administrators.
-- Scoped users remain restricted to their assigned management/site/service/unit/equipment scopes.
-- No business records are modified.
create or replace function private.can_view_org_equipment(_company_id uuid, _equipment_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select
    private.has_company_access(_company_id, array['owner','admin'])
    or exists (
      select 1
      from public.org_equipment e
      left join public.org_units u
        on u.company_id = e.company_id and u.id = e.unit_id
      left join public.org_services sv
        on sv.company_id = e.company_id and sv.id = coalesce(e.service_id, u.service_id)
      left join public.org_sites st
        on st.company_id = e.company_id and st.id = coalesce(e.site_id, u.site_id, sv.site_id)
      where e.company_id = _company_id
        and e.id = _equipment_id
        and private.has_scope_assignment(
          _company_id,
          'view',
          coalesce(st.management_id, sv.management_id),
          coalesce(e.site_id, u.site_id, sv.site_id),
          coalesce(e.service_id, u.service_id),
          null,
          e.unit_id,
          e.id,
          null
        )
    );
$function$;
