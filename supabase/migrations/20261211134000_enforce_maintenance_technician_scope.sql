create or replace function private.iam_personnel_has_equipment_scope(
 p_company_id uuid,p_personnel_id uuid,p_equipment_id uuid
)
returns boolean
language sql
stable
security definer
set search_path=''
as $function$
with recursive equipment as (
 select e.org_node_id,e.site_node_id
 from public.org_equipment e
 where e.company_id=p_company_id and e.id=p_equipment_id
), ancestors(id,parent_id) as (
 select n.id,n.parent_id
 from public.iam_org_nodes n join equipment e on e.org_node_id=n.id
 where n.company_id=p_company_id
 union all
 select n.id,n.parent_id
 from public.iam_org_nodes n join ancestors a on n.id=a.parent_id
 where n.company_id=p_company_id
), descendants(id) as (
 select n.id from public.iam_org_nodes n join equipment e on e.org_node_id=n.id
 where n.company_id=p_company_id
 union all
 select n.id from public.iam_org_nodes n join descendants d on n.parent_id=d.id
 where n.company_id=p_company_id
), allowed_nodes(id) as (
 select id from ancestors
 union select id from descendants
 union select e.site_node_id from equipment e where e.site_node_id is not null
)
select exists(
 select 1 from public.iam_assignments a
 where a.company_id=p_company_id and a.personnel_id=p_personnel_id
  and a.is_active and a.valid_from<=current_date
  and (a.valid_until is null or a.valid_until>=current_date)
  and a.org_node_id in (select id from allowed_nodes)
)
or exists(
 select 1
 from public.iam_user_personnel_links l
 join public.iam_assignments a on a.company_id=l.company_id and a.user_id=l.user_id
 where l.company_id=p_company_id and l.personnel_id=p_personnel_id
  and a.is_active and a.valid_from<=current_date
  and (a.valid_until is null or a.valid_until>=current_date)
  and a.org_node_id in (select id from allowed_nodes)
);
$function$;
revoke all on function private.iam_personnel_has_equipment_scope(uuid,uuid,uuid) from public,anon,authenticated;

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
 if tg_table_name in ('pannes','panne_pieces') and
    not private.iam_personnel_has_equipment_scope(new.company_id,new.technician_personnel_id,new.equipment_id) then
  raise exception 'Le technicien doit être affecté au site, service, département, unité ou équipe de cet équipement avant son affectation au WO.'
   using errcode='23514';
 end if;
 new.technicien:=v_name;
 return new;
end;
$$;
revoke all on function private.validate_maintenance_technician_link() from public,anon,authenticated;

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
 if not private.iam_personnel_has_equipment_scope(v_pm.company_id,v_personnel.id,v_pm.equipment_id)
    and not exists(
      select 1 from public.engineering_pm_resource_assignments a
      where a.company_id=v_pm.company_id and a.pm_id=v_pm.id and a.employee_id=v_personnel.id
       and a.status in ('planned','in_progress')
    ) then
  raise exception 'Le technicien doit avoir une affectation organisationnelle compatible ou une affectation de ressource active sur cette PM.'
   using errcode='23514';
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
