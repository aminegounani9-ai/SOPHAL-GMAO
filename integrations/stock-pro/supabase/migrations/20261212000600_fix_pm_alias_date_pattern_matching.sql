create or replace function public.iam_confirm_pm_performer_alias(
  p_company_id uuid, p_alias text, p_unit text, p_personnel_id uuid, p_reason text
)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
  v_person public.iam_personnel%rowtype;
  v_ids bigint[];
  v_invalid_count integer;
  v_updated_ids bigint[];
  v_canonical_name text;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if nullif(btrim(p_alias), '') is null or nullif(btrim(p_reason), '') is null then raise exception 'Alias and confirmation reason are required'; end if;
  select * into v_person from public.iam_personnel where company_id=p_company_id and id=p_personnel_id;
  if not found then raise exception 'Personnel record not found in this company'; end if;
  v_canonical_name := btrim(concat_ws(' ',v_person.first_name,v_person.last_name));
  with pending as (
    select p.id, coalesce(
      case when p.date_debut ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}' then substring(p.date_debut from '^[0-9]{4}-[0-9]{2}-[0-9]{2}')::date when p.date_debut ~ '^[0-9]{2}[/.][0-9]{2}[/.][0-9]{4}' then to_date(replace(substring(p.date_debut from '^[0-9]{2}[/.][0-9]{2}[/.][0-9]{4}'),'.','/'),'DD/MM/YYYY') end,
      case when p.date_prevue ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}' then substring(p.date_prevue from '^[0-9]{4}-[0-9]{2}-[0-9]{2}')::date when p.date_prevue ~ '^[0-9]{2}[/.][0-9]{2}[/.][0-9]{4}' then to_date(replace(substring(p.date_prevue from '^[0-9]{2}[/.][0-9]{2}[/.][0-9]{4}'),'.','/'),'DD/MM/YYYY') end,
      case when p.date_fin ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}' then substring(p.date_fin from '^[0-9]{4}-[0-9]{2}-[0-9]{2}')::date when p.date_fin ~ '^[0-9]{2}[/.][0-9]{2}[/.][0-9]{4}' then to_date(replace(substring(p.date_fin from '^[0-9]{2}[/.][0-9]{2}[/.][0-9]{4}'),'.','/'),'DD/MM/YYYY') end
    ) as work_date
    from public.pm_realisees p
    where p.company_id=p_company_id and upper(btrim(p.technicien))=upper(btrim(p_alias))
      and upper(btrim(coalesce(p.unite,'')))=upper(btrim(coalesce(p_unit,'')))
      and p.technician_personnel_id is null and p.statut='Réalisée'
  )
  select array_agg(id),count(*) filter(where work_date is null or (v_person.hired_on is not null and work_date<v_person.hired_on) or (v_person.departed_on is not null and work_date>v_person.departed_on) or (v_person.contract_start is not null and work_date<v_person.contract_start) or (v_person.contract_end is not null and work_date>v_person.contract_end))
  into v_ids,v_invalid_count from pending;
  if coalesce(array_length(v_ids,1),0)=0 then raise exception 'No pending realized PM rows found for this alias and unit'; end if;
  if coalesce(v_invalid_count,0)>0 then raise exception 'Employment or contract dates do not cover every PM row, or a PM date cannot be parsed'; end if;
  with updated as (
    update public.pm_realisees set technician_personnel_id=p_personnel_id,technicien=v_canonical_name,date_modification=now()::text
    where company_id=p_company_id and id=any(v_ids) and technician_personnel_id is null and statut='Réalisée' returning id
  )
  select array_agg(id) into v_updated_ids from updated;
  if coalesce(array_length(v_updated_ids,1),0)=0 then raise exception 'No PM rows were updated; they may have been processed concurrently'; end if;
  insert into public.iam_activity_history(company_id,actor_user_id,personnel_id,entity_type,action_key,before_data,after_data,reason)
  values(p_company_id,auth.uid(),p_personnel_id,'pm_performer_alias','confirm_alias_mapping',
    jsonb_build_object('alias',p_alias,'unit',p_unit,'pm_ids',to_jsonb(v_updated_ids)),
    jsonb_build_object('personnel_id',p_personnel_id,'employee_number',v_person.employee_number,'canonical_name',v_canonical_name,'pm_ids',to_jsonb(v_updated_ids)),btrim(p_reason));
  return jsonb_build_object('updated_count',array_length(v_updated_ids,1),'pm_ids',to_jsonb(v_updated_ids),'personnel_id',p_personnel_id,'canonical_name',v_canonical_name);
end;
$$;
revoke all on function public.iam_confirm_pm_performer_alias(uuid,text,text,uuid,text) from public,anon;
grant execute on function public.iam_confirm_pm_performer_alias(uuid,text,text,uuid,text) to authenticated;