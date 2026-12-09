-- SOPHAL GMAO is permanently bound to the existing SOPHAL SPA record.
-- Keep the company row and all company_id relationships; prevent tenant creation/removal.
drop policy if exists companies_insert_creator on public.companies;
drop policy if exists companies_delete_owner on public.companies;

create or replace function private.prevent_multi_company_record()
returns trigger
language plpgsql
set search_path=''
as $function$
begin
  if tg_op='INSERT' then
    raise exception 'SOPHAL GMAO is dedicated to SOPHAL SPA; creating another company is disabled.';
  end if;
  if tg_op='DELETE' then
    raise exception 'The SOPHAL SPA company record is protected and cannot be deleted.';
  end if;
  if tg_op='UPDATE' and new.id is distinct from old.id then
    raise exception 'The SOPHAL SPA company identifier is immutable.';
  end if;
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists prevent_multi_company_insert on public.companies;
create trigger prevent_multi_company_insert
before insert on public.companies
for each row execute function private.prevent_multi_company_record();

drop trigger if exists prevent_sophal_company_delete on public.companies;
create trigger prevent_sophal_company_delete
before delete on public.companies
for each row execute function private.prevent_multi_company_record();

drop trigger if exists prevent_sophal_company_id_change on public.companies;
create trigger prevent_sophal_company_id_change
before update of id on public.companies
for each row execute function private.prevent_multi_company_record();
