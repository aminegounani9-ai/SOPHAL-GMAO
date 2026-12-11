alter table public.iam_user_profiles add column if not exists username text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname='iam_user_profiles_username_format_check') then
    alter table public.iam_user_profiles
      add constraint iam_user_profiles_username_format_check
      check (username is null or username ~ '^[A-Za-z0-9._-]{3,32}$') not valid;
  end if;
end $$;
alter table public.iam_user_profiles validate constraint iam_user_profiles_username_format_check;

create unique index if not exists iam_user_profiles_company_username_uidx
  on public.iam_user_profiles(company_id,lower(username))
  where username is not null and btrim(username)<>'';
