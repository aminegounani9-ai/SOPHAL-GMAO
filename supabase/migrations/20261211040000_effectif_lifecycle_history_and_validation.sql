create table if not exists public.effectif_history (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  effectif_id uuid not null,
  action text not null check (action in ('INSERT','UPDATE','DELETE')),
  old_data jsonb,
  new_data jsonb,
  changed_by uuid references auth.users(id) on delete set null,
  changed_at timestamptz not null default now()
);
create index if not exists effectif_history_company_employee_changed_idx
  on public.effectif_history(company_id,effectif_id,changed_at desc);
alter table public.effectif_history enable row level security;
revoke all on public.effectif_history from anon, authenticated;
grant select on public.effectif_history to authenticated;
drop policy if exists effectif_history_read_admin on public.effectif_history;
create policy effectif_history_read_admin on public.effectif_history
for select to authenticated
using (private.has_company_role(company_id, array['owner','admin']::text[]));

create or replace function private.capture_effectif_history()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row jsonb;
  v_company_id uuid;
  v_effectif_id uuid;
begin
  if tg_op = 'DELETE' then
    v_row := to_jsonb(old);
    v_company_id := old.company_id;
    v_effectif_id := old.id;
    insert into public.effectif_history(company_id,effectif_id,action,old_data,new_data,changed_by)
    values(v_company_id,v_effectif_id,tg_op,to_jsonb(old),null,auth.uid());
    return old;
  elsif tg_op = 'UPDATE' then
    new.updated_at := now();
    v_row := to_jsonb(new);
    v_company_id := new.company_id;
    v_effectif_id := new.id;
    insert into public.effectif_history(company_id,effectif_id,action,old_data,new_data,changed_by)
    values(v_company_id,v_effectif_id,tg_op,to_jsonb(old),v_row,auth.uid());
    return new;
  else
    v_row := to_jsonb(new);
    v_company_id := new.company_id;
    v_effectif_id := new.id;
    insert into public.effectif_history(company_id,effectif_id,action,old_data,new_data,changed_by)
    values(v_company_id,v_effectif_id,tg_op,null,v_row,auth.uid());
    return new;
  end if;
end;
$$;

create or replace function private.validate_effectif_lifecycle()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE'
     and (new.actif is distinct from old.actif
       or new.date_depart is distinct from old.date_depart) then
    if new.actif = false and new.date_depart is null then
      raise exception 'An inactive employee must have a departure date. Use the archive action and provide the effective departure date.';
    end if;
    if new.actif = true and new.date_depart is not null then
      raise exception 'An active employee cannot keep a departure date. Use the reactivate action.';
    end if;
    if new.date_depart is not null
       and new.date_recrutement is not null
       and new.date_depart < new.date_recrutement then
      raise exception 'Departure date cannot be earlier than recruitment date.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists effectif_history_capture on public.effectif;
create trigger effectif_history_capture
after insert or update or delete on public.effectif
for each row execute function private.capture_effectif_history();

drop trigger if exists effectif_lifecycle_validate on public.effectif;
create trigger effectif_lifecycle_validate
before update of actif,date_depart on public.effectif
for each row execute function private.validate_effectif_lifecycle();

revoke all on function private.capture_effectif_history() from public, anon, authenticated;
revoke all on function private.validate_effectif_lifecycle() from public, anon, authenticated;
