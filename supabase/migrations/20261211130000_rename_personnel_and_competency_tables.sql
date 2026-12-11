alter table public.employee_competency_catalog rename to iam_competency_catalog;
alter table public.effectif_competency_assessments rename to iam_personnel_competency_assessments;
alter table public.effectif_development_records rename to iam_personnel_development_records;
alter table public.effectif_history rename to iam_personnel_history;

alter table public.iam_personnel_competency_assessments rename column effectif_id to personnel_id;
alter table public.iam_personnel_development_records rename column effectif_id to personnel_id;
alter table public.iam_personnel_history rename column effectif_id to personnel_id;

alter table public.iam_personnel_history add constraint iam_personnel_history_personnel_fk
 foreign key(company_id,personnel_id) references public.iam_personnel(company_id,id) on delete restrict;

do $$
declare t text;p record;
begin
 foreach t in array array['iam_competency_catalog','iam_personnel_competency_assessments','iam_personnel_development_records','iam_personnel_history'] loop
  for p in select policyname from pg_policies where schemaname='public' and tablename=t loop
   execute format('drop policy %I on public.%I',p.policyname,t);
  end loop;
 end loop;
end $$;

alter table public.iam_competency_catalog enable row level security;
alter table public.iam_personnel_competency_assessments enable row level security;
alter table public.iam_personnel_development_records enable row level security;
alter table public.iam_personnel_history enable row level security;

create policy iam_competency_catalog_select on public.iam_competency_catalog for select to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','view',null));
create policy iam_competency_catalog_insert on public.iam_competency_catalog for insert to authenticated
with check(private.iam_has_permission(company_id,'iam.personnel','create',null));
create policy iam_competency_catalog_update on public.iam_competency_catalog for update to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','edit',null))
with check(private.iam_has_permission(company_id,'iam.personnel','edit',null));
create policy iam_competency_catalog_delete on public.iam_competency_catalog for delete to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','delete',null));

create policy iam_personnel_competencies_select on public.iam_personnel_competency_assessments for select to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','view',null));
create policy iam_personnel_competencies_insert on public.iam_personnel_competency_assessments for insert to authenticated
with check(private.iam_has_permission(company_id,'iam.personnel','create',null));
create policy iam_personnel_competencies_update on public.iam_personnel_competency_assessments for update to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','edit',null))
with check(private.iam_has_permission(company_id,'iam.personnel','edit',null));
create policy iam_personnel_competencies_delete on public.iam_personnel_competency_assessments for delete to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','delete',null));

create policy iam_personnel_development_select on public.iam_personnel_development_records for select to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','view',null));
create policy iam_personnel_development_insert on public.iam_personnel_development_records for insert to authenticated
with check(private.iam_has_permission(company_id,'iam.personnel','create',null));
create policy iam_personnel_development_update on public.iam_personnel_development_records for update to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','edit',null))
with check(private.iam_has_permission(company_id,'iam.personnel','edit',null));
create policy iam_personnel_development_delete on public.iam_personnel_development_records for delete to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','delete',null));

create policy iam_personnel_history_select on public.iam_personnel_history for select to authenticated
using(private.iam_has_permission(company_id,'iam.personnel','view',null));

create or replace function private.capture_iam_personnel_history()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_company uuid;v_personnel uuid;v_action text;v_old jsonb;v_new jsonb;
begin
 v_company:=coalesce(new.company_id,old.company_id);
 v_personnel:=coalesce(new.id,old.id);
 v_action:=tg_op;
 if tg_op in ('UPDATE','DELETE') then v_old:=to_jsonb(old); end if;
 if tg_op in ('INSERT','UPDATE') then v_new:=to_jsonb(new); end if;
 insert into public.iam_personnel_history(company_id,personnel_id,action,old_data,new_data,changed_by,changed_at)
 values(v_company,v_personnel,v_action,v_old,v_new,auth.uid(),now());
 if tg_op='DELETE' then return old; end if;
 return new;
end;
$$;
revoke all on function private.capture_iam_personnel_history() from public,anon,authenticated;

create or replace function private.validate_iam_personnel_lifecycle()
returns trigger language plpgsql set search_path=''
as $$
begin
 if new.employment_status='inactive' and new.departed_on is null then
  raise exception 'Une date de départ est obligatoire pour un dossier Personnel inactif.' using errcode='23514';
 end if;
 if new.employment_status='active' and new.departed_on is not null then
  raise exception 'Un dossier Personnel actif ne peut pas avoir de date de départ.' using errcode='23514';
 end if;
 if new.departed_on is not null and new.hired_on is not null and new.departed_on<new.hired_on then
  raise exception 'La date de départ ne peut pas précéder la date de recrutement.' using errcode='23514';
 end if;
 return new;
end;
$$;
revoke all on function private.validate_iam_personnel_lifecycle() from public,anon,authenticated;

create or replace function private.touch_iam_personnel_updated_at()
returns trigger language plpgsql set search_path=''
as $$ begin new.updated_at:=now();return new;end $$;
revoke all on function private.touch_iam_personnel_updated_at() from public,anon,authenticated;

drop trigger if exists capture_effectif_history on public.effectif;
drop trigger if exists validate_effectif_lifecycle on public.effectif;
drop trigger if exists touch_effectif_updated_at on public.effectif;
create trigger capture_iam_personnel_history after insert or update or delete on public.iam_personnel
for each row execute function private.capture_iam_personnel_history();
create trigger validate_iam_personnel_lifecycle before insert or update of employment_status,departed_on,hired_on on public.iam_personnel
for each row execute function private.validate_iam_personnel_lifecycle();
create trigger touch_iam_personnel_updated_at before update on public.iam_personnel
for each row execute function private.touch_iam_personnel_updated_at();
