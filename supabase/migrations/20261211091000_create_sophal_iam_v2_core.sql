-- SOPHAL GMAO V2 - new centralized IAM, personnel and organization foundation.
-- Additive migration: legacy tables remain online until all consumers are migrated.
create table public.iam_user_profiles (
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid not null,
  display_name text,
  preferred_language text not null default 'fr' check (preferred_language in ('fr','en','ar')),
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (company_id,user_id),
  constraint iam_user_profiles_membership_fk foreign key (company_id,user_id)
    references public.company_members(company_id,user_id) on delete restrict
);

create table public.iam_personnel (
  id uuid primary key,
  company_id uuid not null references public.companies(id) on delete restrict,
  employee_number text,
  last_name text not null,
  first_name text not null,
  job_title text,
  employment_status text not null default 'active' check (employment_status in ('active','inactive')),
  hired_on date,
  departed_on date,
  contract_type text,
  contract_start date,
  contract_end date,
  phone text,
  email text,
  legacy_service_label text,
  legacy_site_label text,
  legacy_role_label text,
  legacy_username text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id,id),
  unique (company_id,employee_number)
);

create table public.iam_user_personnel_links (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid not null,
  personnel_id uuid not null,
  link_method text not null default 'migration' check (link_method in ('migration','manual','provisioning')),
  linked_by uuid,
  created_at timestamptz not null default now(),
  constraint iam_user_personnel_membership_fk foreign key (company_id,user_id)
    references public.company_members(company_id,user_id) on delete restrict,
  constraint iam_user_personnel_personnel_fk foreign key (company_id,personnel_id)
    references public.iam_personnel(company_id,id) on delete restrict,
  unique (company_id,user_id),
  unique (company_id,personnel_id)
);

create table public.iam_org_nodes (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  node_type text not null check (node_type in ('direction','department','service','unit','team','site')),
  parent_id uuid,
  location_node_id uuid,
  code text,
  name text not null,
  description text,
  is_active boolean not null default true,
  archived_at timestamptz,
  sort_order integer not null default 0,
  legacy_source_table text,
  legacy_source_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id,id),
  unique (company_id,legacy_source_table,legacy_source_id),
  constraint iam_org_nodes_parent_fk foreign key (company_id,parent_id)
    references public.iam_org_nodes(company_id,id) on delete restrict,
  constraint iam_org_nodes_location_fk foreign key (company_id,location_node_id)
    references public.iam_org_nodes(company_id,id) on delete restrict,
  constraint iam_org_nodes_not_self_parent check (parent_id is null or parent_id <> id),
  constraint iam_org_nodes_not_self_location check (location_node_id is null or location_node_id <> id)
);

create table public.iam_roles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  role_key text not null,
  label_fr text not null,
  label_en text not null,
  label_ar text not null,
  description text,
  role_kind text not null default 'custom' check (role_kind in ('system','custom')),
  is_active boolean not null default true,
  sort_order integer not null default 100,
  created_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id,id),
  unique (company_id,role_key),
  check (role_key ~ '^[a-z][a-z0-9_]{1,63}$')
);

create table public.iam_user_roles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid not null,
  role_id uuid not null,
  is_primary boolean not null default false,
  assigned_by uuid,
  created_at timestamptz not null default now(),
  constraint iam_user_roles_membership_fk foreign key (company_id,user_id)
    references public.company_members(company_id,user_id) on delete restrict,
  constraint iam_user_roles_role_fk foreign key (company_id,role_id)
    references public.iam_roles(company_id,id) on delete restrict,
  unique (company_id,user_id,role_id)
);
create unique index iam_user_roles_one_primary_idx on public.iam_user_roles(company_id,user_id) where is_primary;

create table public.iam_role_permissions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  role_id uuid not null,
  module_key text not null,
  action_key text not null check (action_key in ('view','create','edit','delete','approve','assign','export','manage')),
  org_node_id uuid,
  is_allowed boolean not null default true,
  created_by uuid,
  created_at timestamptz not null default now(),
  constraint iam_role_permissions_role_fk foreign key (company_id,role_id)
    references public.iam_roles(company_id,id) on delete cascade,
  constraint iam_role_permissions_node_fk foreign key (company_id,org_node_id)
    references public.iam_org_nodes(company_id,id) on delete cascade
);
create unique index iam_role_permissions_unique_idx on public.iam_role_permissions
  (company_id,role_id,module_key,action_key,coalesce(org_node_id,'00000000-0000-0000-0000-000000000000'::uuid));

create table public.iam_user_permissions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid not null,
  module_key text not null,
  action_key text not null check (action_key in ('view','create','edit','delete','approve','assign','export','manage')),
  org_node_id uuid,
  is_allowed boolean not null,
  reason text,
  granted_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint iam_user_permissions_membership_fk foreign key (company_id,user_id)
    references public.company_members(company_id,user_id) on delete cascade,
  constraint iam_user_permissions_node_fk foreign key (company_id,org_node_id)
    references public.iam_org_nodes(company_id,id) on delete cascade
);
create unique index iam_user_permissions_unique_idx on public.iam_user_permissions
  (company_id,user_id,module_key,action_key,coalesce(org_node_id,'00000000-0000-0000-0000-000000000000'::uuid));

create table public.iam_assignments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid,
  personnel_id uuid,
  org_node_id uuid not null,
  node_type text not null check (node_type in ('direction','department','service','unit','team','site')),
  assignment_role text not null default 'member' check (assignment_role in ('member','manager','responsible')),
  is_primary boolean not null default false,
  is_active boolean not null default true,
  valid_from date not null default current_date,
  valid_until date,
  assigned_by uuid,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint iam_assignments_exactly_one_subject check ((user_id is not null)::integer + (personnel_id is not null)::integer = 1),
  constraint iam_assignments_validity check (valid_until is null or valid_until >= valid_from),
  constraint iam_assignments_user_fk foreign key (company_id,user_id)
    references public.company_members(company_id,user_id) on delete restrict,
  constraint iam_assignments_personnel_fk foreign key (company_id,personnel_id)
    references public.iam_personnel(company_id,id) on delete restrict,
  constraint iam_assignments_node_fk foreign key (company_id,org_node_id)
    references public.iam_org_nodes(company_id,id) on delete restrict
);
create unique index iam_assignments_active_user_node_idx on public.iam_assignments(company_id,user_id,org_node_id,assignment_role)
  where user_id is not null and is_active and valid_until is null;
create unique index iam_assignments_active_personnel_node_idx on public.iam_assignments(company_id,personnel_id,org_node_id,assignment_role)
  where personnel_id is not null and is_active and valid_until is null;
create unique index iam_assignments_primary_user_type_idx on public.iam_assignments(company_id,user_id,node_type)
  where user_id is not null and is_primary and is_active and valid_until is null;
create unique index iam_assignments_primary_personnel_type_idx on public.iam_assignments(company_id,personnel_id,node_type)
  where personnel_id is not null and is_primary and is_active and valid_until is null;

create table public.iam_reporting_lines (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  user_id uuid,
  personnel_id uuid,
  manager_user_id uuid,
  manager_personnel_id uuid,
  valid_from date not null default current_date,
  valid_until date,
  created_by uuid,
  created_at timestamptz not null default now(),
  constraint iam_reporting_subject_one check ((user_id is not null)::integer + (personnel_id is not null)::integer = 1),
  constraint iam_reporting_manager_one check ((manager_user_id is not null)::integer + (manager_personnel_id is not null)::integer = 1),
  constraint iam_reporting_not_self check (user_id is null or manager_user_id is null or user_id <> manager_user_id),
  constraint iam_reporting_user_fk foreign key (company_id,user_id) references public.company_members(company_id,user_id) on delete restrict,
  constraint iam_reporting_manager_user_fk foreign key (company_id,manager_user_id) references public.company_members(company_id,user_id) on delete restrict,
  constraint iam_reporting_personnel_fk foreign key (company_id,personnel_id) references public.iam_personnel(company_id,id) on delete restrict,
  constraint iam_reporting_manager_personnel_fk foreign key (company_id,manager_personnel_id) references public.iam_personnel(company_id,id) on delete restrict,
  constraint iam_reporting_validity check (valid_until is null or valid_until >= valid_from)
);
create unique index iam_reporting_active_user_idx on public.iam_reporting_lines(company_id,user_id) where user_id is not null and valid_until is null;
create unique index iam_reporting_active_personnel_idx on public.iam_reporting_lines(company_id,personnel_id) where personnel_id is not null and valid_until is null;

create table public.iam_activity_history (
  id bigint generated always as identity primary key,
  company_id uuid not null references public.companies(id) on delete restrict,
  actor_user_id uuid,
  subject_user_id uuid,
  personnel_id uuid,
  org_node_id uuid,
  entity_type text not null,
  entity_id uuid,
  action_key text not null,
  before_data jsonb,
  after_data jsonb,
  reason text,
  created_at timestamptz not null default now(),
  constraint iam_history_personnel_fk foreign key (company_id,personnel_id) references public.iam_personnel(company_id,id) on delete restrict,
  constraint iam_history_node_fk foreign key (company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict
);

create index iam_personnel_company_status_idx on public.iam_personnel(company_id,employment_status,last_name,first_name);
create index iam_org_nodes_company_parent_idx on public.iam_org_nodes(company_id,parent_id,node_type,is_active);
create index iam_org_nodes_company_type_idx on public.iam_org_nodes(company_id,node_type,is_active);
create index iam_user_profiles_user_idx on public.iam_user_profiles(user_id);
create index iam_user_roles_user_idx on public.iam_user_roles(company_id,user_id);
create index iam_assignments_user_idx on public.iam_assignments(company_id,user_id,is_active);
create index iam_assignments_personnel_idx on public.iam_assignments(company_id,personnel_id,is_active);
create index iam_history_company_created_idx on public.iam_activity_history(company_id,created_at desc);

-- Migrate Personnel dossiers without changing their UUIDs. Organization labels remain as legacy reference fields,
-- not as new assignments. All new organization assignments intentionally start empty.
insert into public.iam_personnel
  (id,company_id,employee_number,last_name,first_name,job_title,employment_status,hired_on,departed_on,
   contract_type,contract_start,contract_end,phone,email,legacy_service_label,legacy_site_label,
   legacy_role_label,legacy_username,notes,created_at,updated_at)
select id,company_id,matricule,coalesce(nom,''),coalesce(prenom,''),fonction,
       case when actif then 'active' else 'inactive' end,date_recrutement,date_depart,
       type_contrat,date_debut_contrat,date_fin_contrat,telephone,email,service,site,role,username,
       commentaire_depart,created_at,updated_at
from public.effectif;

-- One profile row for every existing application membership, including orphaned legacy memberships.
-- The membership UUIDs are preserved. No Auth identities are created, updated or deleted.
insert into public.iam_user_profiles(company_id,user_id,display_name)
select m.company_id,m.user_id,
       coalesce(nullif(trim(concat_ws(' ',p.prenom,p.nom)),''), 
                nullif(trim(coalesce(u.raw_user_meta_data->>'full_name',u.raw_user_meta_data->>'name',u.raw_user_meta_data->>'display_name','')),''))
from public.company_members m
left join public.effectif_user_links l on l.company_id=m.company_id and l.user_id=m.user_id
left join public.effectif p on p.company_id=l.company_id and p.id=l.effectif_id
left join auth.users u on u.id=m.user_id;

-- Preserve the optional, one-to-one link between Auth membership and Personnel.
insert into public.iam_user_personnel_links(company_id,user_id,personnel_id,link_method,linked_by,created_at)
select company_id,user_id,effectif_id,
       case when link_method in ('manual','provisioning') then link_method else 'migration' end,
       linked_by,created_at
from public.effectif_user_links;

-- Seed the requested system roles. Existing specialist roles are retained as company custom roles.
insert into public.iam_roles(company_id,role_key,label_fr,label_en,label_ar,description,role_kind,sort_order)
select c.id,r.role_key,r.label_fr,r.label_en,r.label_ar,
       'Migrated from the previous role catalog.',
       case when r.role_key in ('owner','admin','manager','shift_leader','supervisor','technician','storekeeper','read_only') then 'system' else 'custom' end,
       r.sort_order
from public.companies c
cross join public.user_role_catalog r
on conflict (company_id,role_key) do nothing;

insert into public.iam_roles(company_id,role_key,label_fr,label_en,label_ar,description,role_kind,sort_order)
select id,'read_only','Lecture seule','Read only','قراءة فقط','Accès en lecture seule.','system',90
from public.companies
on conflict (company_id,role_key) do nothing;

-- Preserve every existing role assignment and its primary designation.
insert into public.iam_user_roles(id,company_id,user_id,role_id,is_primary,assigned_by,created_at)
select a.id,a.company_id,a.user_id,r.id,a.is_primary,a.assigned_by,a.created_at
from public.user_role_assignments a
join public.iam_roles r on r.company_id=a.company_id and r.role_key=a.role_key;

-- Migrate existing organization structures into one hierarchy, retaining source UUIDs for traceability.
insert into public.iam_org_nodes(id,company_id,node_type,code,name,description,is_active,legacy_source_table,legacy_source_id,created_at,updated_at)
select id,company_id,'direction',code,name,description,is_active,'org_managements',id,created_at,updated_at
from public.org_managements;

insert into public.iam_org_nodes(id,company_id,node_type,parent_id,code,name,description,is_active,legacy_source_table,legacy_source_id,created_at,updated_at)
select s.id,s.company_id,'site',s.management_id,s.code,s.name,s.address,s.is_active,'org_sites',s.id,s.created_at,s.updated_at
from public.org_sites s;

insert into public.iam_org_nodes(id,company_id,node_type,parent_id,location_node_id,code,name,description,is_active,legacy_source_table,legacy_source_id,created_at,updated_at)
select d.id,d.company_id,'department',coalesce(s.management_id,st.management_id),d.site_id,d.code,d.name,d.description,d.is_active,'org_departments',d.id,d.created_at,d.updated_at
from public.org_departments d
left join public.org_services s on s.company_id=d.company_id and s.id=d.service_id
left join public.org_sites st on st.company_id=d.company_id and st.id=d.site_id;

insert into public.iam_org_nodes(id,company_id,node_type,parent_id,location_node_id,code,name,description,is_active,legacy_source_table,legacy_source_id,created_at,updated_at)
select s.id,s.company_id,'service',
       coalesce((select d.id from public.org_departments d where d.company_id=s.company_id and d.service_id=s.id order by d.created_at limit 1),s.management_id),
       s.site_id,s.code,s.name,s.description,s.is_active,'org_services',s.id,s.created_at,s.updated_at
from public.org_services s;

insert into public.iam_org_nodes(id,company_id,node_type,parent_id,location_node_id,code,name,description,is_active,legacy_source_table,legacy_source_id,created_at,updated_at)
select u.id,u.company_id,'unit',coalesce(u.service_id,u.department_id),u.site_id,u.code,u.name,u.description,u.is_active,'org_units',u.id,u.created_at,u.updated_at
from public.org_units u;

-- Hierarchy and location integrity checks.
create or replace function private.validate_iam_org_node()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
declare parent_type text; location_type text;
begin
  if new.parent_id is not null then
    select node_type into parent_type from public.iam_org_nodes
    where company_id=new.company_id and id=new.parent_id;
    if parent_type is null then raise foreign_key_violation using message='Parent organization node not found in the same company.'; end if;
    if not (
      (new.node_type='department' and parent_type='direction') or
      (new.node_type='service' and parent_type in ('direction','department')) or
      (new.node_type='unit' and parent_type in ('direction','department','service')) or
      (new.node_type='team' and parent_type in ('direction','department','service','unit')) or
      (new.node_type='site' and parent_type='direction')
    ) then raise check_violation using message='Invalid organization hierarchy parent type.'; end if;
    if exists (
      with recursive descendants(id) as (
        select new.id
        union all
        select n.id from public.iam_org_nodes n join descendants d on n.parent_id=d.id where n.company_id=new.company_id
      ) select 1 from descendants where id=new.parent_id
    ) then raise check_violation using message='Organization hierarchy cycle detected.'; end if;
  end if;
  if new.location_node_id is not null then
    select node_type into location_type from public.iam_org_nodes
    where company_id=new.company_id and id=new.location_node_id;
    if location_type <> 'site' then raise check_violation using message='Location node must reference a Site node.'; end if;
  end if;
  return new;
end;
$$;
create trigger iam_org_node_validate before insert or update of parent_id,location_node_id,node_type,company_id
on public.iam_org_nodes for each row execute function private.validate_iam_org_node();

create or replace function private.iam_has_permission(
  p_company_id uuid,
  p_module_key text,
  p_action_key text,
  p_node_id uuid default null
)
returns boolean
language plpgsql
stable
security definer
set search_path = pg_catalog, public, private
as $$
declare actor uuid := auth.uid();
begin
  if actor is null then return false; end if;
  if exists (
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=actor and m.is_active and m.role='owner'
  ) then return true; end if;
  if not exists (
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=actor and m.is_active
  ) then return false; end if;

  if exists (
    select 1 from public.iam_user_permissions up
    where up.company_id=p_company_id and up.user_id=actor
      and up.module_key=p_module_key and up.action_key=p_action_key and not up.is_allowed
      and (up.org_node_id is null or (p_node_id is not null and exists (
        with recursive ancestors(id,parent_id) as (
          select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
          union all
          select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id
          where n.company_id=p_company_id
        ) select 1 from ancestors where id=up.org_node_id
      )))
  ) then return false; end if;

  return exists (
    select 1
    from public.iam_user_permissions up
    where up.company_id=p_company_id and up.user_id=actor and up.is_allowed
      and up.module_key=p_module_key and up.action_key=p_action_key
      and (up.org_node_id is null or (p_node_id is not null and exists (
        with recursive ancestors(id,parent_id) as (
          select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
          union all
          select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id
          where n.company_id=p_company_id
        ) select 1 from ancestors where id=up.org_node_id
      )))
    union all
    select 1
    from public.iam_user_roles ur
    join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
    where ur.company_id=p_company_id and ur.user_id=actor
      and rp.module_key=p_module_key and rp.action_key=p_action_key and rp.is_allowed
      and (rp.org_node_id is null or (p_node_id is not null and exists (
        with recursive ancestors(id,parent_id) as (
          select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
          union all
          select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id
          where n.company_id=p_company_id
        ) select 1 from ancestors where id=rp.org_node_id
      )))
  );
end;
$$;
revoke all on function private.iam_has_permission(uuid,text,text,uuid) from public,anon;
grant execute on function private.iam_has_permission(uuid,text,text,uuid) to authenticated,service_role;

create or replace function private.protect_iam_owner_role()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, private
as $$
declare old_key text; new_key text;
begin
  select role_key into old_key from public.iam_roles where id=old.role_id and company_id=old.company_id;
  if old_key='owner' then
    if tg_op='DELETE' then raise insufficient_privilege using message='The Owner role assignment is protected.'; end if;
    select role_key into new_key from public.iam_roles where id=new.role_id and company_id=new.company_id;
    if new_key <> 'owner' or new.user_id <> old.user_id or new.company_id <> old.company_id then
      raise insufficient_privilege using message='The Owner role assignment cannot be downgraded or transferred.';
    end if;
  end if;
  return case when tg_op='DELETE' then old else new end;
end;
$$;
revoke all on function private.protect_iam_owner_role() from public,anon,authenticated;
create trigger iam_user_roles_owner_guard before update or delete on public.iam_user_roles
for each row execute function private.protect_iam_owner_role();

-- New assignment and permission stores are intentionally empty: no old scope or personnel-unit assignments are copied.
-- The Owner remains globally authorized through the protected active Owner membership.
alter table public.iam_user_profiles enable row level security;
alter table public.iam_personnel enable row level security;
alter table public.iam_user_personnel_links enable row level security;
alter table public.iam_org_nodes enable row level security;
alter table public.iam_roles enable row level security;
alter table public.iam_user_roles enable row level security;
alter table public.iam_role_permissions enable row level security;
alter table public.iam_user_permissions enable row level security;
alter table public.iam_assignments enable row level security;
alter table public.iam_reporting_lines enable row level security;
alter table public.iam_activity_history enable row level security;

create policy iam_profiles_select on public.iam_user_profiles for select to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.users','view',null));
create policy iam_profiles_insert on public.iam_user_profiles for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.users','create',null));
create policy iam_profiles_update on public.iam_user_profiles for update to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.users','edit',null))
with check (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.users','edit',null));

create policy iam_personnel_select on public.iam_personnel for select to authenticated
using (private.iam_has_permission(company_id,'iam.personnel','view',null));
create policy iam_personnel_insert on public.iam_personnel for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.personnel','create',null));
create policy iam_personnel_update on public.iam_personnel for update to authenticated
using (private.iam_has_permission(company_id,'iam.personnel','edit',null))
with check (private.iam_has_permission(company_id,'iam.personnel','edit',null));
create policy iam_personnel_delete on public.iam_personnel for delete to authenticated
using (private.iam_has_permission(company_id,'iam.personnel','delete',null));

create policy iam_links_select on public.iam_user_personnel_links for select to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.users','view',null) or private.iam_has_permission(company_id,'iam.personnel','view',null));
create policy iam_links_insert on public.iam_user_personnel_links for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.personnel','assign',null));
create policy iam_links_update on public.iam_user_personnel_links for update to authenticated
using (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.personnel','assign',null))
with check (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.personnel','assign',null));
create policy iam_links_delete on public.iam_user_personnel_links for delete to authenticated
using (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.personnel','assign',null));

create policy iam_org_nodes_select on public.iam_org_nodes for select to authenticated
using (private.iam_has_permission(company_id,'iam.organization','view',id));
create policy iam_org_nodes_insert on public.iam_org_nodes for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.organization','create',parent_id));
create policy iam_org_nodes_update on public.iam_org_nodes for update to authenticated
using (private.iam_has_permission(company_id,'iam.organization','edit',id))
with check (private.iam_has_permission(company_id,'iam.organization','edit',id));
create policy iam_org_nodes_delete on public.iam_org_nodes for delete to authenticated
using (private.iam_has_permission(company_id,'iam.organization','delete',id));

create policy iam_roles_select on public.iam_roles for select to authenticated
using (exists(select 1 from public.company_members m where m.company_id=iam_roles.company_id and m.user_id=auth.uid() and m.is_active)
       and (role_kind='system' or private.iam_has_permission(company_id,'iam.roles','view',null)));
create policy iam_roles_insert on public.iam_roles for insert to authenticated
with check (role_kind='custom' and private.iam_has_permission(company_id,'iam.roles','manage',null));
create policy iam_roles_update on public.iam_roles for update to authenticated
using (role_kind='custom' and private.iam_has_permission(company_id,'iam.roles','manage',null))
with check (role_kind='custom' and private.iam_has_permission(company_id,'iam.roles','manage',null));
create policy iam_roles_delete on public.iam_roles for delete to authenticated
using (role_kind='custom' and private.iam_has_permission(company_id,'iam.roles','manage',null));

create policy iam_user_roles_select on public.iam_user_roles for select to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.users','view',null) or private.iam_has_permission(company_id,'iam.roles','view',null));
create policy iam_user_roles_insert on public.iam_user_roles for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.roles','manage',null));
create policy iam_user_roles_update on public.iam_user_roles for update to authenticated
using (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.roles','manage',null))
with check (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.roles','manage',null));
create policy iam_user_roles_delete on public.iam_user_roles for delete to authenticated
using (private.iam_has_permission(company_id,'iam.users','assign',null) or private.iam_has_permission(company_id,'iam.roles','manage',null));

create policy iam_role_permissions_select on public.iam_role_permissions for select to authenticated
using (private.iam_has_permission(company_id,'iam.roles','view',org_node_id));
create policy iam_role_permissions_insert on public.iam_role_permissions for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.roles','manage',org_node_id));
create policy iam_role_permissions_update on public.iam_role_permissions for update to authenticated
using (private.iam_has_permission(company_id,'iam.roles','manage',org_node_id))
with check (private.iam_has_permission(company_id,'iam.roles','manage',org_node_id));
create policy iam_role_permissions_delete on public.iam_role_permissions for delete to authenticated
using (private.iam_has_permission(company_id,'iam.roles','manage',org_node_id));

create policy iam_user_permissions_select on public.iam_user_permissions for select to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.users','view',org_node_id));
create policy iam_user_permissions_insert on public.iam_user_permissions for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.users','manage',org_node_id));
create policy iam_user_permissions_update on public.iam_user_permissions for update to authenticated
using (private.iam_has_permission(company_id,'iam.users','manage',org_node_id))
with check (private.iam_has_permission(company_id,'iam.users','manage',org_node_id));
create policy iam_user_permissions_delete on public.iam_user_permissions for delete to authenticated
using (private.iam_has_permission(company_id,'iam.users','manage',org_node_id));

create policy iam_assignments_select on public.iam_assignments for select to authenticated
using ((user_id=auth.uid()) or private.iam_has_permission(company_id,'iam.assignments','view',org_node_id));
create policy iam_assignments_insert on public.iam_assignments for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.assignments','assign',org_node_id));
create policy iam_assignments_update on public.iam_assignments for update to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',org_node_id))
with check (private.iam_has_permission(company_id,'iam.assignments','assign',org_node_id));
create policy iam_assignments_delete on public.iam_assignments for delete to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',org_node_id));

create policy iam_reporting_select on public.iam_reporting_lines for select to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.assignments','view',null));
create policy iam_reporting_insert on public.iam_reporting_lines for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.assignments','assign',null));
create policy iam_reporting_update on public.iam_reporting_lines for update to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',null))
with check (private.iam_has_permission(company_id,'iam.assignments','assign',null));
create policy iam_reporting_delete on public.iam_reporting_lines for delete to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',null));

create policy iam_history_select on public.iam_activity_history for select to authenticated
using (private.iam_has_permission(company_id,'iam.history','view',org_node_id));
