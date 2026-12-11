create or replace function private.touch_effectif_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists effectif_touch_updated_at on public.effectif;
create trigger effectif_touch_updated_at
before update on public.effectif
for each row execute function private.touch_effectif_updated_at();
revoke all on function private.touch_effectif_updated_at() from public, anon, authenticated;
