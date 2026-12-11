alter table public.pannes add column technician_personnel_id uuid;
alter table public.pm_realisees add column technician_personnel_id uuid;
alter table public.panne_pieces add column technician_personnel_id uuid;

-- Link only exact, unambiguous historical name matches. Ambiguous names remain text-only.
with candidates as (
 select w.id,(array_agg(e.id order by e.id))[1] personnel_id,count(*) matches
 from public.pannes w
 join public.iam_personnel e on e.company_id=w.company_id
  and lower(btrim(concat_ws(' ',e.last_name,e.first_name)))=lower(btrim(w.technicien))
 where nullif(btrim(w.technicien),'') is not null
 group by w.id
)
update public.pannes w set technician_personnel_id=c.personnel_id
from candidates c where c.id=w.id and c.matches=1;

with candidates as (
 select w.id,(array_agg(e.id order by e.id))[1] personnel_id,count(*) matches
 from public.pm_realisees w
 join public.iam_personnel e on e.company_id=w.company_id
  and lower(btrim(concat_ws(' ',e.last_name,e.first_name)))=lower(btrim(w.technicien))
 where nullif(btrim(w.technicien),'') is not null
 group by w.id
)
update public.pm_realisees w set technician_personnel_id=c.personnel_id
from candidates c where c.id=w.id and c.matches=1;

update public.panne_pieces pp
set technician_personnel_id=p.technician_personnel_id
from public.pannes p
where p.company_id=pp.company_id and p.id=pp.panne_id
  and p.technician_personnel_id is not null;

alter table public.pannes
 add constraint pannes_company_technician_personnel_fk
 foreign key(company_id,technician_personnel_id)
 references public.iam_personnel(company_id,id) on delete restrict;
alter table public.pm_realisees
 add constraint pm_realisees_company_technician_personnel_fk
 foreign key(company_id,technician_personnel_id)
 references public.iam_personnel(company_id,id) on delete restrict;
alter table public.panne_pieces
 add constraint panne_pieces_company_technician_personnel_fk
 foreign key(company_id,technician_personnel_id)
 references public.iam_personnel(company_id,id) on delete restrict;

create index pannes_company_technician_personnel_idx on public.pannes(company_id,technician_personnel_id);
create index pm_realisees_company_technician_personnel_idx on public.pm_realisees(company_id,technician_personnel_id);
create index panne_pieces_company_technician_personnel_idx on public.panne_pieces(company_id,technician_personnel_id);

comment on column public.pannes.technician_personnel_id is 'Canonical assigned technician from IAM Personnel; legacy technicien text remains a display snapshot.';
comment on column public.pm_realisees.technician_personnel_id is 'Canonical executing technician from IAM Personnel; legacy technicien text remains a display snapshot.';
comment on column public.panne_pieces.technician_personnel_id is 'Canonical technician recorded for this parts-usage event.';

create or replace function private.validate_maintenance_technician_link()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_name text;v_status text;
begin
 if tg_op='UPDATE' and new.technician_personnel_id is not distinct from old.technician_personnel_id
    and new.company_id is not distinct from old.company_id then return new; end if;
 if new.technician_personnel_id is null then return new; end if;
 select e.employment_status,concat_ws(' ',nullif(btrim(e.last_name),''),nullif(btrim(e.first_name),''))
 into v_status,v_name
 from public.iam_personnel e
 where e.company_id=new.company_id and e.id=new.technician_personnel_id;
 if not found or v_status<>'active' then
  raise exception 'Le technicien doit être un dossier Personnel actif de la même entreprise.'
   using errcode='23514';
 end if;
 new.technicien:=v_name;
 return new;
end;
$$;
revoke all on function private.validate_maintenance_technician_link() from public,anon,authenticated;

create trigger validate_pannes_technician_personnel
before insert or update of company_id,technician_personnel_id on public.pannes
for each row execute function private.validate_maintenance_technician_link();
create trigger validate_pm_realisees_technician_personnel
before insert or update of company_id,technician_personnel_id on public.pm_realisees
for each row execute function private.validate_maintenance_technician_link();
create trigger validate_panne_pieces_technician_personnel
before insert or update of company_id,technician_personnel_id on public.panne_pieces
for each row execute function private.validate_maintenance_technician_link();

create or replace function private.complete_engineering_pm(
 p_pm_id bigint,
 p_technician_personnel_id uuid,
 p_technicien text,
 p_date_debut text,
 p_date_fin text,
 p_downtime integer default 0,
 p_commentaire text default null
)
returns bigint language plpgsql security definer set search_path=''
as $function$
declare
 v_pm public.pm_programmees%rowtype;
 v_personnel public.iam_personnel%rowtype;
 v_id bigint;
 v_technicien_normalise text;
 v_personnel_name text;
begin
 if auth.uid() is null then raise exception 'Authentification requise' using errcode='42501'; end if;
 select * into v_pm from public.pm_programmees where id=p_pm_id for update;
 if not found then raise exception 'PM introuvable'; end if;
 if not private.has_module_permission(v_pm.company_id,array['engPm'],'edit')
    or not private.can_access_equipment_tag(v_pm.company_id,v_pm.machine_tag,'edit') then
  raise exception 'Accès refusé : permission Engineering PM ou affectation unité manquante' using errcode='42501';
 end if;
 if not exists(select 1 from public.company_members cm where cm.company_id=v_pm.company_id and cm.user_id=auth.uid() and cm.is_active) then
  raise exception 'Adhésion active requise' using errcode='42501';
 end if;
 select * into v_personnel from public.iam_personnel e
 where e.company_id=v_pm.company_id and e.id=p_technician_personnel_id and e.employment_status='active';
 if not found then raise exception 'Technicien invalide : sélectionnez un membre actif du Personnel de cette société' using errcode='23514'; end if;
 v_personnel_name:=concat_ws(' ',nullif(btrim(v_personnel.last_name),''),nullif(btrim(v_personnel.first_name),''));
 v_technicien_normalise:=upper(regexp_replace(btrim(coalesce(p_technicien,'')),'\s+',' ','g'));
 if v_technicien_normalise<>upper(regexp_replace(btrim(v_personnel_name),'\s+',' ','g')) then
  raise exception 'Le technicien sélectionné ne correspond pas au dossier Personnel.' using errcode='23514';
 end if;
 if v_pm.statut='Réalisée' or exists(select 1 from public.pm_realisees r where r.company_id=v_pm.company_id and r.id_pm_prog=v_pm.id) then
  raise exception 'Cette maintenance préventive a déjà été réalisée' using errcode='23505';
 end if;
 if nullif(btrim(coalesce(p_date_debut,'')),'') is null or nullif(btrim(coalesce(p_date_fin,'')),'') is null then
  raise exception 'Les dates de début et de fin sont obligatoires' using errcode='22007';
 end if;
 if p_date_fin::timestamp<p_date_debut::timestamp then
  raise exception 'La date de fin doit être postérieure à la date de début' using errcode='22007';
 end if;
 insert into public.pm_realisees(
  company_id,uuid,id_pm_prog,equipment_id,machine_tag,machine_designation,unite,
  date_prevue,date_debut,date_fin,downtime,technicien,technician_personnel_id,ponctualite,
  commentaire,statut,date_creation,source
 ) values (
  v_pm.company_id,gen_random_uuid()::text,v_pm.id,v_pm.equipment_id,v_pm.machine_tag,v_pm.machine_designation,v_pm.unite,
  v_pm.date_prevue,p_date_debut,p_date_fin,greatest(coalesce(p_downtime,0),0),v_personnel_name,v_personnel.id,
  case when p_date_fin::date <= (v_pm.date_prevue::date+v_pm.tolerance_jours) then 'À l''heure' else 'En retard' end,
  p_commentaire,'Réalisée',to_char(now(),'YYYY-MM-DD HH24:MI:SS'),'sophal-gmao'
 ) returning id into v_id;
 update public.pm_programmees set statut='Réalisée',date_modification=to_char(now(),'YYYY-MM-DD HH24:MI:SS')
 where id=p_pm_id and company_id=v_pm.company_id;
 return v_id;
end;
$function$;

-- Compatibility overload: legacy callers are accepted only when the name maps to exactly one active Personnel.
create or replace function private.complete_engineering_pm(
 p_pm_id bigint,p_technicien text,p_date_debut text,p_date_fin text,
 p_downtime integer default 0,p_commentaire text default null
)
returns bigint language plpgsql security definer set search_path=''
as $function$
declare v_company uuid;v_matches uuid[];v_personnel_id uuid;
begin
 select company_id into v_company from public.pm_programmees where id=p_pm_id;
 if v_company is null then raise exception 'PM introuvable'; end if;
 select array_agg(e.id order by e.id) into v_matches
 from public.iam_personnel e
 where e.company_id=v_company and e.employment_status='active'
  and upper(regexp_replace(btrim(concat_ws(' ',e.last_name,e.first_name)),'\s+',' ','g'))
      =upper(regexp_replace(btrim(coalesce(p_technicien,'')),'\s+',' ','g'));
 if coalesce(array_length(v_matches,1),0)<>1 then
  raise exception 'Technicien ambigu ou non reconnu. Sélectionnez un dossier Personnel précis.'
   using errcode='23514';
 end if;
 v_personnel_id:=v_matches[1];
 return private.complete_engineering_pm(p_pm_id,v_personnel_id,p_technicien,p_date_debut,p_date_fin,p_downtime,p_commentaire);
end;
$function$;

create or replace function public.complete_engineering_pm(
 p_pm_id bigint,p_technician_personnel_id uuid,p_technicien text,
 p_date_debut text,p_date_fin text,p_downtime integer,p_commentaire text
)
returns bigint language sql set search_path=''
as $function$
 select private.complete_engineering_pm(p_pm_id,p_technician_personnel_id,p_technicien,p_date_debut,p_date_fin,p_downtime,p_commentaire)
$function$;

revoke all on function private.complete_engineering_pm(bigint,uuid,text,text,text,integer,text) from public,anon;
grant execute on function private.complete_engineering_pm(bigint,uuid,text,text,text,integer,text) to authenticated,service_role;
revoke all on function public.complete_engineering_pm(bigint,uuid,text,text,text,integer,text) from public,anon;
grant execute on function public.complete_engineering_pm(bigint,uuid,text,text,text,integer,text) to authenticated,service_role;
