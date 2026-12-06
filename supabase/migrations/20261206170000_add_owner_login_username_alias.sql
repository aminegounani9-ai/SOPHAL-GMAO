create table public.account_login_aliases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  company_id uuid not null references public.companies(id) on delete cascade,
  username text not null check (length(trim(username)) between 3 and 80),
  login_email text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index account_login_aliases_username_lower_uidx on public.account_login_aliases (lower(trim(username)));
create unique index account_login_aliases_user_uidx on public.account_login_aliases (user_id);
alter table public.account_login_aliases enable row level security;
revoke all on public.account_login_aliases from public, anon, authenticated;
grant all on public.account_login_aliases to service_role;
insert into public.account_login_aliases (user_id, company_id, username, login_email, is_active)
values ('aea77c36-991d-4930-b9b7-749b9558468a', '496c6d2b-df22-4859-af96-48196b0a39c3', 'gounani amine', 'gnnamine@gmail.com', true);
update auth.users
set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb) || jsonb_build_object('full_name','Gounani Amine','username','gounani amine'),
    updated_at = now()
where id = 'aea77c36-991d-4930-b9b7-749b9558468a';
