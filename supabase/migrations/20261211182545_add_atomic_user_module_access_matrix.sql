create or replace function public.iam_replace_user_module_access(
  p_company_id uuid,
  p_user_id uuid,
  p_module_keys text[]
)
returns void
language plpgsql
security definer
set search_path=''
as $$
declare
  actor uuid:=auth.uid();
  selected_keys text[]:=coalesce(p_module_keys,array[]::text[]);
  module_keys constant text[]:=array[
    'iam.users','iam.personnel','iam.organization','iam.assignments','iam.roles','iam.history',
    'engDashboard','engSettings','engBreakdowns','engBreakdownList','engStats','engPm',
    'engOperating','engParts','engRequests','engSop','equipment','projects','spareParts',
    'requests','categories','stock','warehouses','transfers','inventory','locations','reports','settings'
  ];
begin
  if actor is null then
    raise exception 'Authentification requise' using errcode='42501';
  end if;
  if not private.iam_has_permission(p_company_id,'iam.users','manage',null) then
    raise exception 'Permission IAM users.manage requise' using errcode='42501';
  end if;
  if not exists(
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=p_user_id
  ) then
    raise exception 'Utilisateur introuvable';
  end if;
  if private.iam_is_owner(p_company_id,p_user_id) then
    raise exception 'Les accès du compte Owner sont protégés' using errcode='42501';
  end if;
  if exists(select 1 from unnest(selected_keys) k where k is null or not (k=any(module_keys))) then
    raise exception 'La liste contient un module non autorisé';
  end if;

  delete from public.iam_user_permissions
  where company_id=p_company_id
    and user_id=p_user_id
    and action_key='view'
    and org_node_id is null
    and module_key=any(module_keys);

  insert into public.iam_user_permissions(
    company_id,user_id,module_key,action_key,org_node_id,is_allowed,granted_by,updated_at
  )
  select p_company_id,p_user_id,k,'view',null,(k=any(selected_keys)),actor,now()
  from unnest(module_keys) as k;
end;
$$;

revoke all on function public.iam_replace_user_module_access(uuid,uuid,text[]) from public,anon;
grant execute on function public.iam_replace_user_module_access(uuid,uuid,text[]) to authenticated;
