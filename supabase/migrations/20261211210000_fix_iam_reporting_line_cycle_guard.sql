create or replace function private.validate_iam_reporting_line()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_subject_key text;
  v_manager_key text;
  linked_personnel_id uuid;
  subject_active boolean;
  subject_employment_status text;
  manager_active boolean;
  manager_employment_status text;
  cycle_found boolean;
  overlap_found boolean;
begin
  if new.valid_until is not null and new.valid_until<new.valid_from then
    raise check_violation using message='Reporting line end date must not precede its start date.';
  end if;

  if new.user_id is not null then
    select is_active into subject_active
    from public.company_members
    where company_id=new.company_id and user_id=new.user_id;
    if subject_active is distinct from true then
      raise check_violation using message='A reporting subject user must be active in the same company.';
    end if;

    linked_personnel_id:=null;
    select personnel_id into linked_personnel_id
    from public.iam_user_personnel_links
    where company_id=new.company_id and user_id=new.user_id;
    v_subject_key:=case when linked_personnel_id is not null then 'personnel:'||linked_personnel_id::text else 'user:'||new.user_id::text end;
  else
    select employment_status into subject_employment_status
    from public.iam_personnel
    where company_id=new.company_id and id=new.personnel_id;
    if subject_employment_status is distinct from 'active' then
      raise check_violation using message='A reporting subject Personnel record must be active.';
    end if;
    v_subject_key:='personnel:'||new.personnel_id::text;
  end if;

  if new.manager_user_id is not null then
    select is_active into manager_active
    from public.company_members
    where company_id=new.company_id and user_id=new.manager_user_id;
    if manager_active is distinct from true then
      raise check_violation using message='A reporting manager must be an active user in the same company.';
    end if;
    linked_personnel_id:=null;
    select personnel_id into linked_personnel_id
    from public.iam_user_personnel_links
    where company_id=new.company_id and user_id=new.manager_user_id;
    v_manager_key:=case when linked_personnel_id is not null then 'personnel:'||linked_personnel_id::text else 'user:'||new.manager_user_id::text end;
  else
    select employment_status into manager_employment_status
    from public.iam_personnel
    where company_id=new.company_id and id=new.manager_personnel_id;
    if manager_employment_status is distinct from 'active' then
      raise check_violation using message='A reporting manager Personnel record must be active.';
    end if;
    v_manager_key:='personnel:'||new.manager_personnel_id::text;
  end if;

  if v_subject_key=v_manager_key then
    raise check_violation using message='A person cannot report to themselves.';
  end if;

  with existing_edges(edge_subject_key,edge_manager_key) as (
    select
      case
        when rl.user_id is not null then coalesce('personnel:'||sl.personnel_id::text,'user:'||rl.user_id::text)
        else 'personnel:'||rl.personnel_id::text
      end,
      case
        when rl.manager_user_id is not null then coalesce('personnel:'||ml.personnel_id::text,'user:'||rl.manager_user_id::text)
        else 'personnel:'||rl.manager_personnel_id::text
      end
    from public.iam_reporting_lines rl
    left join public.iam_user_personnel_links sl on sl.company_id=rl.company_id and sl.user_id=rl.user_id
    left join public.iam_user_personnel_links ml on ml.company_id=rl.company_id and ml.user_id=rl.manager_user_id
    where rl.company_id=new.company_id
      and rl.id is distinct from new.id
      and rl.valid_from<=coalesce(new.valid_until,'infinity'::date)
      and (rl.valid_until is null or rl.valid_until>=new.valid_from)
  ),
  recursive_chain(node_key) as (
    select v_manager_key
    union
    select e.edge_manager_key
    from existing_edges e
    join recursive_chain c on e.edge_subject_key=c.node_key
  )
  select exists(select 1 from recursive_chain where node_key=v_subject_key) into cycle_found;

  if cycle_found then
    raise check_violation using message='Reporting hierarchy cycle detected.';
  end if;

  with existing_subjects as (
    select
      case
        when rl.user_id is not null then coalesce('personnel:'||sl.personnel_id::text,'user:'||rl.user_id::text)
        else 'personnel:'||rl.personnel_id::text
      end as existing_subject_key,
      daterange(rl.valid_from,coalesce(rl.valid_until,'infinity'::date),'[]') as period
    from public.iam_reporting_lines rl
    left join public.iam_user_personnel_links sl on sl.company_id=rl.company_id and sl.user_id=rl.user_id
    where rl.company_id=new.company_id and rl.id is distinct from new.id
  )
  select exists(
    select 1 from existing_subjects
    where existing_subjects.existing_subject_key=v_subject_key
      and existing_subjects.period && daterange(new.valid_from,coalesce(new.valid_until,'infinity'::date),'[]')
  ) into overlap_found;

  if overlap_found then
    raise unique_violation using message='A reporting line already exists for this person during the selected period.';
  end if;

  return new;
end;
$function$;

revoke all on function private.validate_iam_reporting_line() from public,anon,authenticated;
