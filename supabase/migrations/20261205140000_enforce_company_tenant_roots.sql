-- Attach every tenant-scoped public base table to the canonical company record.
-- Live preflight: 48 tables had no company_id -> companies.id FK; every table had 0 orphan company IDs.
-- The migration only adds validated foreign keys; it does not modify or delete business rows.

do $$
declare r record; constraint_name text;
begin
  for r in
    select c.table_name
    from information_schema.columns c
    join information_schema.tables t on t.table_schema=c.table_schema and t.table_name=c.table_name and t.table_type='BASE TABLE'
    where c.table_schema='public' and c.column_name='company_id' and c.table_name<>'companies'
      and not exists (
        select 1
        from information_schema.key_column_usage k
        join information_schema.table_constraints tc on tc.constraint_name=k.constraint_name and tc.constraint_schema=k.constraint_schema
        join information_schema.constraint_column_usage u on u.constraint_name=tc.constraint_name and u.constraint_schema=tc.constraint_schema
        where tc.constraint_type='FOREIGN KEY'
          and k.table_schema='public' and k.table_name=c.table_name and k.column_name='company_id'
          and u.table_schema='public' and u.table_name='companies' and u.column_name='id'
      )
    order by c.table_name
  loop
    constraint_name := left('fk_'||r.table_name||'_company_id',63);
    if not exists (select 1 from pg_constraint where conname=constraint_name and conrelid=to_regclass('public.'||r.table_name)) then
      execute format('alter table public.%I add constraint %I foreign key(company_id) references public.companies(id) on update cascade on delete restrict not valid',r.table_name,constraint_name);
    end if;
    execute format('alter table public.%I validate constraint %I',r.table_name,constraint_name);
  end loop;
end $$;
