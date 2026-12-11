alter table public.iam_assignments
  add column if not exists service_node_id uuid;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.iam_assignments'::regclass
      and conname = 'iam_assignments_service_node_fk'
  ) then
    alter table public.iam_assignments
      add constraint iam_assignments_service_node_fk
      foreign key (company_id, service_node_id)
      references public.iam_org_nodes(company_id, id)
      on delete restrict;
  end if;
end $$;

update public.iam_assignments a
set service_node_id = u.parent_id
from public.iam_org_nodes u
join public.iam_org_nodes s
  on s.id = u.parent_id and s.node_type = 'service'
where a.unit_node_id = u.id
  and a.company_id = u.company_id
  and a.service_node_id is null;

create or replace function private.iam_validate_simple_assignment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_site public.iam_org_nodes%rowtype;
  v_unit public.iam_org_nodes%rowtype;
  v_service public.iam_org_nodes%rowtype;
begin
  if new.unit_node_id is null
     and new.site_node_id is null
     and new.service_node_id is null then
    return new;
  end if;

  if new.unit_node_id is null or new.site_node_id is null then
    raise exception 'Une affectation simplifiée doit contenir un site et une unité.';
  end if;

  select * into v_site
  from public.iam_org_nodes
  where company_id = new.company_id and id = new.site_node_id;

  select * into v_unit
  from public.iam_org_nodes
  where company_id = new.company_id and id = new.unit_node_id;

  if v_site.id is null or v_site.node_type <> 'site' or not v_site.is_active then
    raise exception 'Le site sélectionné est invalide ou inactif.';
  end if;

  if v_unit.id is null or v_unit.node_type <> 'unit' or not v_unit.is_active then
    raise exception 'L’unité sélectionnée est invalide ou inactive.';
  end if;

  if v_unit.location_node_id is distinct from v_site.id then
    raise exception 'L’unité ne dépend pas du site sélectionné.';
  end if;

  if new.service_node_id is null then
    new.service_node_id := v_unit.parent_id;
  end if;

  select * into v_service
  from public.iam_org_nodes
  where company_id = new.company_id and id = new.service_node_id;

  if v_service.id is null or v_service.node_type <> 'service' or not v_service.is_active then
    raise exception 'Le service sélectionné est invalide ou inactif.';
  end if;

  if v_service.location_node_id is distinct from v_site.id
     or v_unit.parent_id is distinct from v_service.id then
    raise exception 'Le service, le site et l’unité ne correspondent pas dans l’organigramme.';
  end if;

  if new.org_node_id is distinct from v_unit.id then
    raise exception 'La portée de l’affectation doit correspondre à l’unité.';
  end if;

  new.node_type := 'unit';
  return new;
end;
$function$;

create index if not exists iam_assignments_service_scope_idx
  on public.iam_assignments(company_id, service_node_id, user_id)
  where is_active and user_id is not null;
