alter table public.iam_assignments
  add column if not exists site_node_id uuid,
  add column if not exists unit_node_id uuid,
  add column if not exists function_name text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname='iam_assignments_site_node_fk') then
    alter table public.iam_assignments
      add constraint iam_assignments_site_node_fk
      foreign key (company_id, site_node_id)
      references public.iam_org_nodes(company_id, id)
      on delete restrict;
  end if;
  if not exists (select 1 from pg_constraint where conname='iam_assignments_unit_node_fk') then
    alter table public.iam_assignments
      add constraint iam_assignments_unit_node_fk
      foreign key (company_id, unit_node_id)
      references public.iam_org_nodes(company_id, id)
      on delete restrict;
  end if;
end $$;

create index if not exists iam_assignments_company_site_idx
  on public.iam_assignments(company_id, site_node_id)
  where site_node_id is not null;

create index if not exists iam_assignments_company_unit_idx
  on public.iam_assignments(company_id, unit_node_id)
  where unit_node_id is not null;

create or replace function private.iam_validate_simple_assignment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_site public.iam_org_nodes%rowtype;
  v_unit public.iam_org_nodes%rowtype;
begin
  if new.unit_node_id is null and new.site_node_id is null then
    return new;
  end if;
  if new.unit_node_id is null or new.site_node_id is null then
    raise exception 'Une affectation simplifiée doit contenir un site et une unité.';
  end if;
  select * into v_site from public.iam_org_nodes where company_id=new.company_id and id=new.site_node_id;
  select * into v_unit from public.iam_org_nodes where company_id=new.company_id and id=new.unit_node_id;
  if v_site.id is null or v_site.node_type <> 'site' or not v_site.is_active then
    raise exception 'Le site sélectionné est invalide ou inactif.';
  end if;
  if v_unit.id is null or v_unit.node_type <> 'unit' or not v_unit.is_active then
    raise exception 'L’unité sélectionnée est invalide ou inactive.';
  end if;
  if v_unit.location_node_id is distinct from v_site.id then
    raise exception 'L’unité ne dépend pas du site sélectionné.';
  end if;
  if new.org_node_id is distinct from v_unit.id then
    raise exception 'La portée de l’affectation doit correspondre à l’unité.';
  end if;
  new.node_type := 'unit';
  return new;
end;
$$;

drop trigger if exists iam_assignments_validate_simple on public.iam_assignments;
create trigger iam_assignments_validate_simple
before insert or update of company_id, org_node_id, node_type, site_node_id, unit_node_id
on public.iam_assignments
for each row execute function private.iam_validate_simple_assignment();
