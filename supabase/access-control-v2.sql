-- SOPHAL GMAO Access Control V2
-- Additive migration package. Review and apply only after migration-history reconciliation.
-- Existing operational, HR, stock, and legacy access data are deliberately retained.
begin;

create table if not exists public.access_roles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  role_key text not null,
  label text not null,
  description text,
  is_system boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(company_id, role_key),
  unique(company_id, id)
);

create table if not exists public.access_role_permissions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  role_id uuid not null,
  module_key text not null,
  action_key text not null check (action_key in
    ('view','create','edit','delete','approve','validate','export','assign','manage','issue','receive','transfer','inventory')),
  allowed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint access_role_permissions_role_fk
    foreign key(company_id, role_id) references public.access_roles(company_id,id) on delete cascade,
  unique(company_id, role_id, module_key, action_key)
);

create table if not exists public.access_user_roles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid not null references auth.users(id) on delete restrict,
  role_id uuid not null,
  assigned_by uuid references auth.users(id) on delete set null,
  valid_from timestamptz not null default now(),
  valid_until timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  constraint access_user_roles_role_fk
    foreign key(company_id, role_id) references public.access_roles(company_id,id) on delete restrict
);

create table if not exists public.access_user_assignments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid not null references auth.users(id) on delete restrict,
  assignment_type text not null check (assignment_type in
    ('site','management','department','service','unit','team','warehouse','equipment')),
  assignment_id uuid not null,
  is_primary boolean not null default false,
  is_active boolean not null default true,
  assigned_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique(company_id,id),
  unique(company_id,user_id,assignment_type,assignment_id)
);


-- Preserve permissions attached to each organizational/warehouse scope.
create table if not exists public.access_user_assignment_permissions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  assignment_id uuid not null,
  module_key text not null,
  action_key text not null check (action_key in
    ('view','create','edit','delete','approve','validate','export','assign','manage','issue','receive','transfer','inventory')),
  allowed boolean not null default false,
  created_at timestamptz not null default now(),
  constraint access_assignment_permissions_assignment_company_fk
    foreign key(company_id,assignment_id)
    references public.access_user_assignments(company_id,id) on delete cascade,
  unique(company_id,assignment_id,module_key,action_key)
);

create table if not exists public.access_user_permission_overrides (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid not null references auth.users(id) on delete restrict,
  module_key text not null,
  action_key text not null check (action_key in
    ('view','create','edit','delete','approve','validate','export','assign','manage','issue','receive','transfer','inventory')),
  allowed boolean not null,
  reason text not null,
  expires_at timestamptz,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique(company_id,user_id,module_key,action_key)
);

create unique index if not exists effectif_company_id_id_uidx on public.effectif(company_id,id);

create table if not exists public.access_employee_accounts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  effectif_id uuid not null,
  user_id uuid unique references auth.users(id) on delete restrict,
  username text not null,
  status text not null default 'not_provisioned'
    check (status in ('not_provisioned','provisioning','active','suspended','departed','error')),
  must_change_password boolean not null default true,
  password_initialized_at timestamptz,
  provisioned_at timestamptz,
  last_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(company_id,effectif_id),
  unique(company_id,username),
  constraint access_employee_accounts_effectif_company_fk
    foreign key(company_id,effectif_id) references public.effectif(company_id,id) on delete restrict
);

create table if not exists public.access_audit_logs (
  id bigint generated always as identity primary key,
  company_id uuid not null references public.companies(id) on delete restrict,
  actor_user_id uuid references auth.users(id) on delete set null,
  subject_user_id uuid references auth.users(id) on delete set null,
  event_key text not null,
  module_key text,
  entity_table text,
  entity_id text,
  reason text,
  before_data jsonb,
  after_data jsonb,
  ip_address inet,
  user_agent text,
  created_at timestamptz not null default now()
);

create index if not exists access_user_roles_lookup_idx
  on public.access_user_roles(company_id,user_id) where is_active;
create index if not exists access_user_assignments_lookup_idx
  on public.access_user_assignments(company_id,user_id,assignment_type) where is_active;
create index if not exists access_user_assignment_permissions_lookup_idx
  on public.access_user_assignment_permissions(company_id,assignment_id,module_key);
create index if not exists access_role_permissions_lookup_idx
  on public.access_role_permissions(company_id,role_id,module_key);
create index if not exists access_audit_logs_timeline_idx
  on public.access_audit_logs(company_id,created_at desc);
create index if not exists access_employee_accounts_status_idx
  on public.access_employee_accounts(company_id,status);

alter table public.access_roles enable row level security;
alter table public.access_role_permissions enable row level security;
alter table public.access_user_roles enable row level security;
alter table public.access_user_assignments enable row level security;
alter table public.access_user_permission_overrides enable row level security;
alter table public.access_user_assignment_permissions enable row level security;
alter table public.access_employee_accounts enable row level security;
alter table public.access_audit_logs enable row level security;

-- Read own effective access; only company administrators can administer role catalogs.
drop policy if exists access_roles_read_admin on public.access_roles;
create policy access_roles_read_admin on public.access_roles for select to authenticated
using (private.has_company_access(company_id, array['owner','admin']));
drop policy if exists access_roles_write_admin on public.access_roles;
create policy access_roles_write_admin on public.access_roles for all to authenticated
using (private.has_company_access(company_id, array['owner','admin']))
with check (private.has_company_access(company_id, array['owner','admin']));

drop policy if exists access_role_permissions_read on public.access_role_permissions;
create policy access_role_permissions_read on public.access_role_permissions for select to authenticated
using (private.has_company_access(company_id, array['owner','admin']));
drop policy if exists access_role_permissions_write on public.access_role_permissions;
create policy access_role_permissions_write on public.access_role_permissions for all to authenticated
using (private.has_company_access(company_id, array['owner','admin']))
with check (private.has_company_access(company_id, array['owner','admin']));

drop policy if exists access_user_roles_read on public.access_user_roles;
create policy access_user_roles_read on public.access_user_roles for select to authenticated
using (user_id = (select auth.uid()) or private.has_company_access(company_id, array['owner','admin']));
drop policy if exists access_user_roles_write on public.access_user_roles;
create policy access_user_roles_write on public.access_user_roles for all to authenticated
using (private.has_company_access(company_id, array['owner','admin']))
with check (private.has_company_access(company_id, array['owner','admin']));

drop policy if exists access_user_assignments_read on public.access_user_assignments;
create policy access_user_assignments_read on public.access_user_assignments for select to authenticated
using (user_id = (select auth.uid()) or private.has_company_access(company_id, array['owner','admin']));
drop policy if exists access_user_assignments_write on public.access_user_assignments;
create policy access_user_assignments_write on public.access_user_assignments for all to authenticated
using (private.has_company_access(company_id, array['owner','admin']))
with check (private.has_company_access(company_id, array['owner','admin']));


drop policy if exists access_assignment_permissions_read on public.access_user_assignment_permissions;
create policy access_assignment_permissions_read on public.access_user_assignment_permissions for select to authenticated
using (
  exists (
    select 1 from public.access_user_assignments a
    where a.id = assignment_id and a.company_id = access_user_assignment_permissions.company_id
      and (a.user_id = (select auth.uid()) or private.has_company_access(company_id, array['owner','admin']))
  )
);
drop policy if exists access_assignment_permissions_write on public.access_user_assignment_permissions;
create policy access_assignment_permissions_write on public.access_user_assignment_permissions for all to authenticated
using (private.has_company_access(company_id, array['owner','admin']))
with check (private.has_company_access(company_id, array['owner','admin']));

drop policy if exists access_user_overrides_read on public.access_user_permission_overrides;
create policy access_user_overrides_read on public.access_user_permission_overrides for select to authenticated
using (user_id = (select auth.uid()) or private.has_company_access(company_id, array['owner','admin']));
drop policy if exists access_user_overrides_write on public.access_user_permission_overrides;
create policy access_user_overrides_write on public.access_user_permission_overrides for all to authenticated
using (private.has_company_access(company_id, array['owner','admin']))
with check (private.has_company_access(company_id, array['owner','admin']));

drop policy if exists access_employee_accounts_read on public.access_employee_accounts;
create policy access_employee_accounts_read on public.access_employee_accounts for select to authenticated
using (private.has_company_access(company_id, array['owner','admin']));
drop policy if exists access_employee_accounts_write on public.access_employee_accounts;
create policy access_employee_accounts_write on public.access_employee_accounts for all to authenticated
using (private.has_company_access(company_id, array['owner','admin']))
with check (private.has_company_access(company_id, array['owner','admin']));

drop policy if exists access_audit_logs_read on public.access_audit_logs;
create policy access_audit_logs_read on public.access_audit_logs for select to authenticated
using (private.has_company_access(company_id, array['owner','admin']));
drop policy if exists access_audit_logs_insert_self on public.access_audit_logs;
create policy access_audit_logs_insert_self on public.access_audit_logs for insert to authenticated
with check (actor_user_id = (select auth.uid()) and
  (private.has_company_access(company_id, array['owner','admin']) or subject_user_id = (select auth.uid())));

-- No UPDATE or DELETE policy is intentionally provided for audit history.
commit;
