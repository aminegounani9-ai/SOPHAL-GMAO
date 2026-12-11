do $$
declare
  v_programmees_qual text;
  v_realisees_qual text;
  v_owner_clause text := $owner$
    exists(
      select 1
      from public.company_members m
      join public.iam_user_roles ur on ur.company_id=m.company_id and ur.user_id=m.user_id
      join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
      where m.company_id=__COMPANY_ID__
        and m.user_id=(select auth.uid())
        and m.is_active
        and r.role_key='owner'
        and r.is_active
    )
  $owner$;
begin
  select qual into v_programmees_qual from pg_policies
  where schemaname='public' and tablename='pm_programmees' and policyname='pm_programmees_read_scoped';
  select qual into v_realisees_qual from pg_policies
  where schemaname='public' and tablename='pm_realisees' and policyname='pm_realisees_read_scoped';
  if v_programmees_qual is null or v_realisees_qual is null then
    raise exception 'PM read policies are missing; aborting safe optimization.';
  end if;
  if v_programmees_qual not ilike '%r.role_key%' then
    execute format('alter policy pm_programmees_read_scoped on public.pm_programmees using ((%s) or (%s))',replace(v_owner_clause,'__COMPANY_ID__','pm_programmees.company_id'),v_programmees_qual);
  end if;
  if v_realisees_qual not ilike '%r.role_key%' then
    execute format('alter policy pm_realisees_read_scoped on public.pm_realisees using ((%s) or (%s))',replace(v_owner_clause,'__COMPANY_ID__','pm_realisees.company_id'),v_realisees_qual);
  end if;
end $$;
