-- Link the exact MERZOUG performer to the existing historical Personnel record.
-- This is a historical attribution only; it does not reactivate the employee.
update public.pm_realisees pm
set technician_personnel_id = p.id
from public.iam_personnel p
where pm.id = 1331
  and pm.technician_personnel_id is null
  and p.company_id = pm.company_id
  and p.employee_number = '3504'
  and pm.date_debut ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}'
  and p.hired_on is not null
  and coalesce(p.departed_on, p.contract_end) is not null
  and pm.date_debut::timestamp::date between p.hired_on and coalesce(p.departed_on, p.contract_end);