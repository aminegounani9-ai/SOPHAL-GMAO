-- Rebuild test spare-part unit assignments from the authoritative equipment compatibility mapping.
-- Compatibility rows are fully resolved to active equipment and matching units for this company.
delete from public.spare_part_unit_assignments
where company_id = '496c6d2b-df22-4859-af96-48196b0a39c3';

insert into public.spare_part_unit_assignments (company_id, product_id, unit_id)
select distinct c.company_id, c.product_id, c.unit_id
from public.spare_part_equipment_compatibility c
join public.org_equipment e
  on e.company_id = c.company_id
 and e.id = c.equipment_id
 and e.unit_id = c.unit_id
where c.company_id = '496c6d2b-df22-4859-af96-48196b0a39c3'
  and c.product_id is not null
  and c.unit_id is not null;
