-- Enforce polymorphic user scope references against the correct company-owned entity.
create or replace function private.validate_user_scope_assignment_target()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
declare
  target_exists boolean := false;
begin
  case new.scope_type
    when 'management' then
      select exists(select 1 from public.org_managements x where x.id = new.scope_id and x.company_id = new.company_id) into target_exists;
    when 'site' then
      select exists(select 1 from public.org_sites x where x.id = new.scope_id and x.company_id = new.company_id) into target_exists;
    when 'service' then
      select exists(select 1 from public.org_services x where x.id = new.scope_id and x.company_id = new.company_id) into target_exists;
    when 'department' then
      select exists(select 1 from public.org_departments x where x.id = new.scope_id and x.company_id = new.company_id) into target_exists;
    when 'unit' then
      select exists(select 1 from public.org_units x where x.id = new.scope_id and x.company_id = new.company_id) into target_exists;
    when 'warehouse' then
      select exists(select 1 from public.warehouses x where x.id = new.scope_id and x.company_id = new.company_id) into target_exists;
    when 'equipment' then
      select exists(select 1 from public.org_equipment x where x.id = new.scope_id and x.company_id = new.company_id) into target_exists;
    else
      target_exists := false;
  end case;

  if not target_exists then
    raise foreign_key_violation using
      message = format('Invalid %s scope target for this company.', new.scope_type),
      constraint = 'user_scope_assignments_target_company_fk';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_validate_user_scope_assignment_target on public.user_scope_assignments;
create trigger trg_validate_user_scope_assignment_target
before insert or update of company_id, scope_type, scope_id
on public.user_scope_assignments
for each row execute function private.validate_user_scope_assignment_target();
