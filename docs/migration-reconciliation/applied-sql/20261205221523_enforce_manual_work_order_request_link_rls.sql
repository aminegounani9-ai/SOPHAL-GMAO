
create or replace function private.can_link_spare_part_request_to_work_order(
  _company_id uuid,
  _panne_id bigint,
  _request_id uuid,
  _created_by uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    auth.uid() is not null
    and _created_by = (select auth.uid())
    and private.has_company_access(_company_id)
    and private.has_module_permission(_company_id, array['requests','spareParts'], 'edit')
    and exists (
      select 1
      from public.pannes p
      join public.org_equipment e
        on e.company_id = p.company_id
       and e.id = p.equipment_id
      join public.spare_part_requests r
        on r.company_id = p.company_id
       and r.id = _request_id
      where p.company_id = _company_id
        and p.id = _panne_id
        and p.equipment_id is not null
        and r.equipment_id = p.equipment_id
        and (
          nullif(btrim(r.work_order_reference), '') is null
          or btrim(r.work_order_reference) = p.wo
        )
        and private.can_access_spare_request(_company_id, _request_id, 'edit')
        and private.can_access_spare_part_scope(
          _company_id, e.site_id, e.unit_id, e.service_id,
          e.department_id, e.id, 'edit'
        )
        and not exists (
          select 1
          from public.engineering_stock_work_order_links l
          where l.company_id = _company_id
            and l.spare_part_request_id = _request_id
        )
    );
$function$;

revoke all on function private.can_link_spare_part_request_to_work_order(uuid, bigint, uuid, uuid)
  from public, anon, authenticated;
grant execute on function private.can_link_spare_part_request_to_work_order(uuid, bigint, uuid, uuid)
  to authenticated;

drop policy if exists engineering_stock_work_order_links_insert
  on public.engineering_stock_work_order_links;
create policy engineering_stock_work_order_links_insert
  on public.engineering_stock_work_order_links
  for insert
  to authenticated
  with check (
    private.can_link_spare_part_request_to_work_order(
      company_id, panne_id, spare_part_request_id, created_by
    )
  );

create unique index if not exists engineering_stock_work_order_links_one_request_per_company
  on public.engineering_stock_work_order_links(company_id, spare_part_request_id);

grant insert on table public.engineering_stock_work_order_links to authenticated;
revoke insert on table public.engineering_stock_work_order_links from anon;

create or replace function public.link_existing_spare_part_request_to_work_order(
  p_company_id uuid,
  p_panne_id bigint,
  p_request_id uuid
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_link_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  if not private.can_link_spare_part_request_to_work_order(
    p_company_id, p_panne_id, p_request_id, auth.uid()
  ) then
    raise exception 'Liaison refusée : société, WO, équipement, demande ou droits non conformes'
      using errcode = '42501';
  end if;

  insert into public.engineering_stock_work_order_links (
    company_id, panne_id, spare_part_request_id, created_by
  )
  values (
    p_company_id, p_panne_id, p_request_id, auth.uid()
  )
  returning id into v_link_id;

  return v_link_id;
exception
  when unique_violation then
    raise exception 'Cette demande magasin est déjà liée à un ordre de travail'
      using errcode = '23505';
end;
$function$;

revoke all on function public.link_existing_spare_part_request_to_work_order(uuid, bigint, uuid)
  from public, anon, authenticated;
grant execute on function public.link_existing_spare_part_request_to_work_order(uuid, bigint, uuid)
  to authenticated;
