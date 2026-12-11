-- Authorization only inherits grants from active roles.
-- Direct user permissions remain independent and deny rules still override allows.

CREATE OR REPLACE FUNCTION private.iam_has_permission(p_company_id uuid, p_module_key text, p_action_key text, p_node_id uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := auth.uid();
begin
 if actor is null then return false; end if;
 if private.iam_is_active_owner(p_company_id,actor) then return true; end if;
 if not exists(
   select 1 from public.company_members m
   where m.company_id=p_company_id and m.user_id=actor and m.is_active
 ) then return false; end if;

 if exists(
   select 1 from public.iam_user_permissions up
   where up.company_id=p_company_id and up.user_id=actor
     and up.module_key=p_module_key and up.action_key=p_action_key
     and not up.is_allowed
     and (
       up.org_node_id is null
       or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,up.org_node_id))
       or (
         p_node_id is not null
         and exists(
           with recursive ancestors(id,parent_id) as (
             select n.id,n.parent_id from public.iam_org_nodes n
             where n.company_id=p_company_id and n.id=p_node_id
             union all
             select n.id,n.parent_id from public.iam_org_nodes n
             join ancestors a on n.id=a.parent_id
             where n.company_id=p_company_id
           )
           select 1 from ancestors where id=up.org_node_id
         )
         and private.iam_user_has_org_scope(p_company_id,p_node_id)
       )
     )
 ) then return false; end if;

 if exists(
   select 1
   from public.iam_user_roles ur
   join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id and r.is_active
   join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
   where ur.company_id=p_company_id and ur.user_id=actor
     and rp.module_key=p_module_key and rp.action_key=p_action_key
     and not rp.is_allowed
     and (
       rp.org_node_id is null
       or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,rp.org_node_id))
       or (
         p_node_id is not null
         and exists(
           with recursive ancestors(id,parent_id) as (
             select n.id,n.parent_id from public.iam_org_nodes n
             where n.company_id=p_company_id and n.id=p_node_id
             union all
             select n.id,n.parent_id from public.iam_org_nodes n
             join ancestors a on n.id=a.parent_id
             where n.company_id=p_company_id
           )
           select 1 from ancestors where id=rp.org_node_id
         )
         and private.iam_user_has_org_scope(p_company_id,p_node_id)
       )
     )
 ) then return false; end if;

 return
   exists(
     select 1 from public.iam_user_permissions up
     where up.company_id=p_company_id and up.user_id=actor
       and up.module_key=p_module_key and up.action_key=p_action_key and up.is_allowed
       and (
         up.org_node_id is null
         or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,up.org_node_id))
         or (
           p_node_id is not null
           and exists(
             with recursive ancestors(id,parent_id) as (
               select n.id,n.parent_id from public.iam_org_nodes n
               where n.company_id=p_company_id and n.id=p_node_id
               union all
               select n.id,n.parent_id from public.iam_org_nodes n
               join ancestors a on n.id=a.parent_id
               where n.company_id=p_company_id
             )
             select 1 from ancestors where id=up.org_node_id
           )
           and private.iam_user_has_org_scope(p_company_id,p_node_id)
         )
       )
   )
   or exists(
     select 1
     from public.iam_user_roles ur
     join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id and r.is_active
     join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
     where ur.company_id=p_company_id and ur.user_id=actor
       and rp.module_key=p_module_key and rp.action_key=p_action_key and rp.is_allowed
       and (
         rp.org_node_id is null
         or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,rp.org_node_id))
         or (
           p_node_id is not null
           and exists(
             with recursive ancestors(id,parent_id) as (
               select n.id,n.parent_id from public.iam_org_nodes n
               where n.company_id=p_company_id and n.id=p_node_id
               union all
               select n.id,n.parent_id from public.iam_org_nodes n
               join ancestors a on n.id=a.parent_id
               where n.company_id=p_company_id
             )
             select 1 from ancestors where id=rp.org_node_id
           )
           and private.iam_user_has_org_scope(p_company_id,p_node_id)
         )
       )
   );
end;
$function$;

CREATE OR REPLACE FUNCTION private.iam_is_active_owner(p_company_id uuid, p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(
  select 1
  from public.company_members m
  join public.iam_user_roles ur on ur.company_id=m.company_id and ur.user_id=m.user_id
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where m.company_id=p_company_id
    and m.user_id=p_user_id
    and m.is_active
    and r.role_key='owner'
    and r.is_active
 )
$function$;

CREATE OR REPLACE FUNCTION private.iam_user_has_permission_for_node(p_company_id uuid, p_user_id uuid, p_module_keys text[], p_action_key text, p_node_id uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare k text;
begin
 if private.iam_is_active_owner(p_company_id,p_user_id) then return true; end if;
 if not exists(
   select 1 from public.company_members m
   where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active
 ) then return false; end if;

 foreach k in array p_module_keys loop
  if exists(
    select 1 from public.iam_user_permissions up
    where up.company_id=p_company_id and up.user_id=p_user_id
      and up.module_key=k and up.action_key=p_action_key and not up.is_allowed
      and (
        up.org_node_id is null
        or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,up.org_node_id))
        or (
          p_node_id is not null
          and exists(
            with recursive a(id,parent_id) as (
              select n.id,n.parent_id from public.iam_org_nodes n
              where n.company_id=p_company_id and n.id=p_node_id
              union all
              select n.id,n.parent_id from public.iam_org_nodes n
              join a on n.id=a.parent_id where n.company_id=p_company_id
            )
            select 1 from a where id=up.org_node_id
          )
          and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)
        )
      )
  ) then return false; end if;

  if exists(
    select 1
    from public.iam_user_roles ur
    join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id and r.is_active
    join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
    where ur.company_id=p_company_id and ur.user_id=p_user_id
      and rp.module_key=k and rp.action_key=p_action_key and not rp.is_allowed
      and (
        rp.org_node_id is null
        or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,rp.org_node_id))
        or (
          p_node_id is not null
          and exists(
            with recursive a(id,parent_id) as (
              select n.id,n.parent_id from public.iam_org_nodes n
              where n.company_id=p_company_id and n.id=p_node_id
              union all
              select n.id,n.parent_id from public.iam_org_nodes n
              join a on n.id=a.parent_id where n.company_id=p_company_id
            )
            select 1 from a where id=rp.org_node_id
          )
          and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)
        )
      )
  ) then return false; end if;

  if exists(
    select 1 from public.iam_user_permissions up
    where up.company_id=p_company_id and up.user_id=p_user_id
      and up.module_key=k and up.action_key=p_action_key and up.is_allowed
      and (
        up.org_node_id is null
        or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,up.org_node_id))
        or (
          p_node_id is not null
          and exists(
            with recursive a(id,parent_id) as (
              select n.id,n.parent_id from public.iam_org_nodes n
              where n.company_id=p_company_id and n.id=p_node_id
              union all
              select n.id,n.parent_id from public.iam_org_nodes n
              join a on n.id=a.parent_id where n.company_id=p_company_id
            )
            select 1 from a where id=up.org_node_id
          )
          and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)
        )
      )
  ) then return true; end if;

  if exists(
    select 1
    from public.iam_user_roles ur
    join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id and r.is_active
    join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
    where ur.company_id=p_company_id and ur.user_id=p_user_id
      and rp.module_key=k and rp.action_key=p_action_key and rp.is_allowed
      and (
        rp.org_node_id is null
        or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,rp.org_node_id))
        or (
          p_node_id is not null
          and exists(
            with recursive a(id,parent_id) as (
              select n.id,n.parent_id from public.iam_org_nodes n
              where n.company_id=p_company_id and n.id=p_node_id
              union all
              select n.id,n.parent_id from public.iam_org_nodes n
              join a on n.id=a.parent_id where n.company_id=p_company_id
            )
            select 1 from a where id=rp.org_node_id
          )
          and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)
        )
      )
  ) then return true; end if;
 end loop;
 return false;
end;
$function$;
