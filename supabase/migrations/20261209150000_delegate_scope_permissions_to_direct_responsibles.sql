-- SOPHAL SPA is the only tenant. This migration delegates data-scope assignment
-- only to an active direct responsible, and only within that responsible's exact scope
-- and permission set. Module permissions remain controlled by owner/admin.

create or replace function private.can_delegate_user_scope_assignment(
  _company_id uuid,
  _target_user_id uuid,
  _scope_type text,
  _scope_id uuid,
  _can_view boolean,
  _can_create boolean,
  _can_edit boolean,
  _can_delete boolean,
  _can_approve boolean,
  _can_issue boolean,
  _can_receive boolean,
  _can_transfer boolean,
  _can_inventory boolean,
  _projects_can_view boolean,
  _projects_can_create boolean,
  _projects_can_edit boolean,
  _projects_can_delete boolean,
  _projects_can_approve boolean
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    private.has_company_access(_company_id, array['owner','admin'])
    or exists (
      select 1
      from public.company_members manager
      join public.company_members target
        on target.company_id = manager.company_id
       and target.reports_to_user_id = manager.user_id
       and target.user_id = _target_user_id
       and target.is_active
      join public.user_scope_assignments own_scope
        on own_scope.company_id = manager.company_id
       and own_scope.user_id = manager.user_id
       and own_scope.scope_type = _scope_type
       and own_scope.scope_id = _scope_id
      where manager.company_id = _company_id
        and manager.user_id = (select auth.uid())
        and manager.is_active
        and manager.role = any(array['director','manager','supervisor']::text[])
        and (not _can_view or own_scope.can_view)
        and (not _can_create or own_scope.can_create)
        and (not _can_edit or own_scope.can_edit)
        and (not _can_delete or own_scope.can_delete)
        and (not _can_approve or own_scope.can_approve)
        and (not _can_issue or own_scope.can_issue)
        and (not _can_receive or own_scope.can_receive)
        and (not _can_transfer or own_scope.can_transfer)
        and (not _can_inventory or own_scope.can_inventory)
        and (not _projects_can_view or own_scope.projects_can_view)
        and (not _projects_can_create or own_scope.projects_can_create)
        and (not _projects_can_edit or own_scope.projects_can_edit)
        and (not _projects_can_delete or own_scope.projects_can_delete)
        and (not _projects_can_approve or own_scope.projects_can_approve)
    );
$function$;

drop policy if exists user_scope_assignments_delegate_insert on public.user_scope_assignments;
create policy user_scope_assignments_delegate_insert
on public.user_scope_assignments
for insert to authenticated
with check (private.can_delegate_user_scope_assignment(
  company_id,user_id,scope_type,scope_id,
  can_view,can_create,can_edit,can_delete,can_approve,can_issue,can_receive,can_transfer,can_inventory,
  projects_can_view,projects_can_create,projects_can_edit,projects_can_delete,projects_can_approve
));

drop policy if exists user_scope_assignments_delegate_update on public.user_scope_assignments;
create policy user_scope_assignments_delegate_update
on public.user_scope_assignments
for update to authenticated
using (private.can_delegate_user_scope_assignment(
  company_id,user_id,scope_type,scope_id,
  can_view,can_create,can_edit,can_delete,can_approve,can_issue,can_receive,can_transfer,can_inventory,
  projects_can_view,projects_can_create,projects_can_edit,projects_can_delete,projects_can_approve
))
with check (private.can_delegate_user_scope_assignment(
  company_id,user_id,scope_type,scope_id,
  can_view,can_create,can_edit,can_delete,can_approve,can_issue,can_receive,can_transfer,can_inventory,
  projects_can_view,projects_can_create,projects_can_edit,projects_can_delete,projects_can_approve
));

drop policy if exists user_scope_assignments_delegate_delete on public.user_scope_assignments;
create policy user_scope_assignments_delegate_delete
on public.user_scope_assignments
for delete to authenticated
using (
  private.has_company_access(company_id, array['owner','admin'])
  or exists (
    select 1
    from public.company_members manager
    join public.company_members target
      on target.company_id=manager.company_id
     and target.reports_to_user_id=manager.user_id
     and target.user_id=user_scope_assignments.user_id
     and target.is_active
    join public.user_scope_assignments own_scope
      on own_scope.company_id=manager.company_id
     and own_scope.user_id=manager.user_id
     and own_scope.scope_type=user_scope_assignments.scope_type
     and own_scope.scope_id=user_scope_assignments.scope_id
    where manager.company_id=user_scope_assignments.company_id
      and manager.user_id=(select auth.uid())
      and manager.is_active
      and manager.role=any(array['director','manager','supervisor']::text[])
      and own_scope.can_view
  )
);

create or replace function public.list_company_users_with_names(p_company_id uuid)
returns table(
  user_id uuid,
  email text,
  full_name text,
  role text,
  is_active boolean,
  created_at timestamptz,
  can_manage boolean
)
language plpgsql
security definer
set search_path = ''
as $function$
declare caller_role text;
begin
  if auth.uid() is null then
    raise exception 'Not authorized' using errcode='42501';
  end if;

  select cm.role into caller_role
  from public.company_members cm
  where cm.company_id=p_company_id
    and cm.user_id=auth.uid()
    and cm.is_active;

  if caller_role is null or (
    caller_role not in ('owner','admin','director','manager','supervisor')
    and not (
      caller_role='project_responsible'
      and exists (
        select 1 from public.projects p
        where p.company_id=p_company_id
          and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
      )
    )
  ) then
    raise exception 'Not authorized' using errcode='42501';
  end if;

  return query
  select
    cm.user_id,
    au.email::text,
    coalesce(
      nullif(trim(au.raw_user_meta_data->>'full_name'),''),
      nullif(trim(au.raw_user_meta_data->>'name'),''),
      'Utilisateur'
    )::text,
    cm.role,
    cm.is_active,
    cm.created_at,
    case
      when caller_role in ('owner','admin') then cm.user_id<>auth.uid()
      when caller_role='director' then cm.user_id<>auth.uid()
        and cm.reports_to_user_id=auth.uid()
        and cm.role=any(array['manager','supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[])
      when caller_role='manager' then cm.user_id<>auth.uid()
        and cm.reports_to_user_id=auth.uid()
        and cm.role=any(array['supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[])
      when caller_role='supervisor' then cm.user_id<>auth.uid()
        and cm.reports_to_user_id=auth.uid()
        and cm.role=any(array['shift_leader','technician','viewer','staff']::text[])
      else false
    end as can_manage
  from public.company_members cm
  join auth.users au on au.id=cm.user_id
  where cm.company_id=p_company_id
    and cm.user_id<>auth.uid()
    and (
      caller_role in ('owner','admin')
      or (
        caller_role in ('director','manager','supervisor')
        and cm.reports_to_user_id=auth.uid()
      )
      or (
        caller_role='project_responsible'
        and exists (
          select 1
          from public.project_team_members ptm
          join public.projects p
            on p.company_id=ptm.company_id and p.id=ptm.project_id
          where ptm.company_id=p_company_id
            and ptm.user_id=cm.user_id
            and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
        )
      )
    )
  order by cm.created_at desc;
end;
$function$;
