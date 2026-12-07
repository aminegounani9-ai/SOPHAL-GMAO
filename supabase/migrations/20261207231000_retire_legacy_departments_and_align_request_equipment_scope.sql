-- Retire legacy Department configuration while retaining all linked history.
update public.org_departments
set is_active=false,updated_at=now()
where company_id='496c6d2b-df22-4859-af96-48196b0a39c3'
  and is_active=true;

-- Keep requests synchronized with their explicitly linked canonical equipment.
-- Request statuses, request lines, issued quantities and stock movements are untouched.
update public.spare_part_requests r
set site_id=e.site_id,
    unit_id=e.unit_id,
    service_id=e.service_id,
    equipment_tag=e.equipment_tag,
    updated_at=now()
from public.org_equipment e
where r.company_id='496c6d2b-df22-4859-af96-48196b0a39c3'
  and e.company_id=r.company_id
  and e.id=r.equipment_id
  and (
    r.site_id is distinct from e.site_id
    or r.unit_id is distinct from e.unit_id
    or r.service_id is distinct from e.service_id
    or r.equipment_tag is distinct from e.equipment_tag
  );
