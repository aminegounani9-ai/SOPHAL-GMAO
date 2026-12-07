-- Admin-reviewed mapping of legacy Engineering employee assignment labels.
-- This table does not rewrite effectif_unites or grant permissions by itself.
create table if not exists public.engineering_legacy_scope_mappings (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  legacy_label text not null,
  scope_type text not null check (scope_type in ('management','site','service','department','unit')),
  scope_id uuid not null,
  created_by uuid references auth.users(id) on delete set null,
  updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint engineering_legacy_scope_mappings_label_unique unique (company_id, legacy_label),
  constraint engineering_legacy_scope_mappings_label_nonempty check (length(btrim(legacy_label)) > 0)
);
create index if not exists engineering_legacy_scope_mappings_scope_idx
  on public.engineering_legacy_scope_mappings(company_id, scope_type, scope_id);
alter table public.engineering_legacy_scope_mappings enable row level security;
drop policy if exists engineering_legacy_scope_mappings_admin_read on public.engineering_legacy_scope_mappings;
create policy engineering_legacy_scope_mappings_admin_read
  on public.engineering_legacy_scope_mappings for select
  using (private.has_company_access(company_id, array['owner','admin']));
drop policy if exists engineering_legacy_scope_mappings_admin_insert on public.engineering_legacy_scope_mappings;
create policy engineering_legacy_scope_mappings_admin_insert
  on public.engineering_legacy_scope_mappings for insert
  with check (
    private.has_company_access(company_id, array['owner','admin'])
    and created_by = auth.uid()
    and (
      (scope_type='management' and exists(select 1 from public.org_managements x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='site' and exists(select 1 from public.org_sites x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='service' and exists(select 1 from public.org_services x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='department' and exists(select 1 from public.org_departments x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='unit' and exists(select 1 from public.org_units x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
    )
  );
drop policy if exists engineering_legacy_scope_mappings_admin_update on public.engineering_legacy_scope_mappings;
create policy engineering_legacy_scope_mappings_admin_update
  on public.engineering_legacy_scope_mappings for update
  using (private.has_company_access(company_id, array['owner','admin']))
  with check (
    private.has_company_access(company_id, array['owner','admin'])
    and updated_by = auth.uid()
    and (
      (scope_type='management' and exists(select 1 from public.org_managements x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='site' and exists(select 1 from public.org_sites x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='service' and exists(select 1 from public.org_services x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='department' and exists(select 1 from public.org_departments x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
      or (scope_type='unit' and exists(select 1 from public.org_units x where x.company_id=engineering_legacy_scope_mappings.company_id and x.id=scope_id))
    )
  );
drop policy if exists engineering_legacy_scope_mappings_admin_delete on public.engineering_legacy_scope_mappings;
create policy engineering_legacy_scope_mappings_admin_delete
  on public.engineering_legacy_scope_mappings for delete
  using (private.has_company_access(company_id, array['owner','admin']));
