drop policy if exists operating_time_read_scoped on public.operating_time;
create policy operating_time_read_scoped on public.operating_time
for select to authenticated
using(
 exists(
  select 1
  from public.company_members m
  join public.iam_user_roles ur on ur.company_id=m.company_id and ur.user_id=m.user_id
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where m.company_id=operating_time.company_id
    and m.user_id=(select auth.uid())
    and m.is_active
    and r.role_key='owner'
    and r.is_active
 )
 or (
  private.has_module_permission(company_id,ARRAY['engOperating','engDashboard','engStats'],'view')
  and (
   (equipment_id is not null and private.can_view_org_equipment(company_id,equipment_id))
   or (
    equipment_id is null
    and nullif(btrim(machine),'') is not null
    and private.can_access_equipment_tag(company_id,machine,'view')
   )
  )
 )
);
