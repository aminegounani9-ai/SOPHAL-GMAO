-- Add only explicit product/unit scope already recorded in spare_part_details.
-- Products with equipment compatibility keep that compatibility as their source of truth.
-- No stock quantities, movements, requests, or historical records are changed.
insert into public.spare_part_unit_assignments (company_id, product_id, unit_id)
select d.company_id, d.product_id, d.unit_id
from public.spare_part_details d
where d.company_id = '496c6d2b-df22-4859-af96-48196b0a39c3'
  and d.unit_id is not null
  and not exists (
    select 1
    from public.spare_part_unit_assignments a
    where a.company_id = d.company_id
      and a.product_id = d.product_id
      and a.unit_id = d.unit_id
  )
  and not exists (
    select 1
    from public.spare_part_equipment_compatibility c
    where c.company_id = d.company_id
      and c.product_id = d.product_id
  );
