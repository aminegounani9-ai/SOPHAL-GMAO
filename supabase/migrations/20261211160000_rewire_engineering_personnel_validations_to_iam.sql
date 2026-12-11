create or replace function private.complete_engineering_pm(p_pm_id bigint,p_technicien text,p_date_debut text,p_date_fin text,p_downtime integer default 0,p_commentaire text default null)
returns bigint language plpgsql security definer set search_path to '' as $function$
declare v_pm public.pm_programmees%rowtype; v_id bigint; v_technicien_normalise text;
begin
 if auth.uid() is null then raise exception 'Authentification requise' using errcode='42501'; end if;
 select * into v_pm from public.pm_programmees where id=p_pm_id for update;
 if not found then raise exception 'PM introuvable'; end if;
 if not private.has_module_permission(v_pm.company_id,array['engPm'],'edit') or not private.can_access_equipment_tag(v_pm.company_id,v_pm.machine_tag,'edit') then
  raise exception 'Accès refusé : permission Engineering PM ou affectation unité manquante' using errcode='42501';
 end if;
 if not exists(select 1 from public.company_members cm where cm.company_id=v_pm.company_id and cm.user_id=auth.uid() and cm.is_active) then
  raise exception 'Adhésion active requise' using errcode='42501';
 end if;
 v_technicien_normalise:=upper(regexp_replace(btrim(coalesce(p_technicien,'')),'\\s+',' ','g'));
 if v_technicien_normalise='' or not exists(
  select 1 from public.iam_personnel e where e.company_id=v_pm.company_id and e.employment_status='active'
   and upper(regexp_replace(btrim(concat_ws(' ',nullif(btrim(e.last_name),''),nullif(btrim(e.first_name),''))),'\\s+',' ','g'))=v_technicien_normalise
 ) then raise exception 'Technicien invalide : sélectionnez un membre actif du Personnel de cette société' using errcode='23514'; end if;
 if v_pm.statut='Réalisée' or exists(select 1 from public.pm_realisees r where r.company_id=v_pm.company_id and r.id_pm_prog=v_pm.id) then
  raise exception 'Cette maintenance préventive a déjà été réalisée' using errcode='23505';
 end if;
 if nullif(btrim(coalesce(p_date_debut,'')),'') is null or nullif(btrim(coalesce(p_date_fin,'')),'') is null then raise exception 'Les dates de début et de fin sont obligatoires' using errcode='22007'; end if;
 if p_date_fin::timestamp<p_date_debut::timestamp then raise exception 'La date de fin doit être postérieure à la date de début' using errcode='22007'; end if;
 insert into public.pm_realisees(company_id,uuid,id_pm_prog,equipment_id,machine_tag,machine_designation,unite,date_prevue,date_debut,date_fin,downtime,technicien,ponctualite,commentaire,statut,date_creation,source)
 values(v_pm.company_id,gen_random_uuid()::text,v_pm.id,v_pm.equipment_id,v_pm.machine_tag,v_pm.machine_designation,v_pm.unite,v_pm.date_prevue,p_date_debut,p_date_fin,greatest(coalesce(p_downtime,0),0),btrim(p_technicien),
 case when p_date_fin::date<=(v_pm.date_prevue::date+v_pm.tolerance_jours) then 'À l''heure' else 'En retard' end,p_commentaire,'Réalisée',to_char(now(),'YYYY-MM-DD HH24:MI:SS'),'sophal-gmao') returning id into v_id;
 update public.pm_programmees set statut='Réalisée',date_modification=to_char(now(),'YYYY-MM-DD HH24:MI:SS') where id=p_pm_id and company_id=v_pm.company_id;
 return v_id;
end;$function$;

create or replace function private.validate_engineering_employee_unavailability()
returns trigger language plpgsql security definer set search_path to '' as $function$
declare v_employee record;
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.employee_id::text,0));
 select e.id,e.employment_status,e.hired_on,e.departed_on into v_employee from public.iam_personnel e where e.id=new.employee_id and e.company_id=new.company_id for share;
 if not found then raise exception 'Collaborateur introuvable dans cette société.' using errcode='23503'; end if;
 if new.starts_at>=new.ends_at then raise exception 'La fin de période doit être postérieure au début.' using errcode='23514'; end if;
 if new.approval_status='approved' and exists(select 1 from public.engineering_pm_resource_assignments a where a.company_id=new.company_id and a.employee_id=new.employee_id and a.status in ('planned','in_progress') and a.planned_start<new.ends_at and a.planned_end>new.starts_at) then
  raise exception 'Impossible de valider cette indisponibilité : une affectation PM active chevauche cette période.' using errcode='23P01';
 end if;
 new.updated_at:=now(); new.updated_by:=auth.uid(); if tg_op='INSERT' then new.created_by:=coalesce(new.created_by,auth.uid()); end if;
 return new;
end;$function$;

create or replace function private.validate_engineering_pm_resource_assignment()
returns trigger language plpgsql security definer set search_path to '' as $function$
declare v_machine_tag text; v_equipment_id uuid; v_staff record;
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.employee_id::text,0));
 select p.machine_tag,p.equipment_id into v_machine_tag,v_equipment_id from public.pm_programmees p where p.id=new.pm_id and p.company_id=new.company_id for share;
 if not found then raise exception 'La PM sélectionnée est introuvable dans cette société.' using errcode='23503'; end if;
 select e.id,e.employment_status,e.hired_on,e.departed_on into v_staff from public.iam_personnel e where e.id=new.employee_id and e.company_id=new.company_id for share;
 if not found then raise exception 'Le collaborateur sélectionné est introuvable dans cette société.' using errcode='23503'; end if;
 if v_staff.employment_status<>'active' or (v_staff.departed_on is not null and v_staff.departed_on<new.planned_start::date) then raise exception 'Un collaborateur inactif ou ayant quitté l''entreprise à cette date ne peut pas être affecté.' using errcode='23514'; end if;
 if v_staff.hired_on is not null and v_staff.hired_on>new.planned_start::date then raise exception 'La date planifiée précède la date de recrutement du collaborateur.' using errcode='23514'; end if;
 new.machine_tag:=v_machine_tag; new.equipment_id:=v_equipment_id; new.updated_at:=now(); new.updated_by:=auth.uid(); if tg_op='INSERT' then new.created_by:=coalesce(new.created_by,auth.uid()); end if;
 if new.status in ('planned','in_progress') and exists(select 1 from public.engineering_pm_resource_assignments a where a.company_id=new.company_id and a.employee_id=new.employee_id and a.status in ('planned','in_progress') and a.id is distinct from new.id and a.planned_start<new.planned_end and a.planned_end>new.planned_start) then
  raise exception 'Conflit de planning : ce collaborateur possède déjà une intervention sur cette plage horaire.' using errcode='23P01';
 end if;
 return new;
end;$function$;
