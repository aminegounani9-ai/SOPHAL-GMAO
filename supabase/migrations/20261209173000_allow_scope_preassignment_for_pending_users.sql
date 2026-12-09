-- Scope rows can be prepared for pending users; their account remains unable to sign in
-- until Owner/Admin approves company_members.is_active.
create or replace function private.validate_scope_assignment()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  valid_scope boolean := false;
begin
  if not exists (
    select 1 from public.company_members m
    where m.company_id=new.company_id and m.user_id=new.user_id
  ) then
    raise exception 'L’utilisateur doit être membre de SOPHAL SPA.';
  end if;

  case new.scope_type
    when 'management' then
      select exists(select 1 from public.org_managements x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
    when 'site' then
      select exists(select 1 from public.org_sites x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
    when 'unit' then
      select exists(select 1 from public.org_units x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
    when 'service' then
      select exists(select 1 from public.org_services x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
    when 'department' then
      select exists(select 1 from public.org_departments x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
    when 'equipment' then
      select exists(select 1 from public.org_equipment x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
    when 'warehouse' then
      select exists(select 1 from public.warehouses x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
    else
      valid_scope:=false;
  end case;

  if not valid_scope then
    raise exception 'Le périmètre sélectionné est invalide ou appartient à une autre organisation.';
  end if;
  return new;
end;
$function$;
