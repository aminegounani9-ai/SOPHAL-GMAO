CREATE OR REPLACE FUNCTION public.complete_engineering_pm(
  p_pm_id bigint,
  p_technicien text,
  p_date_debut text,
  p_date_fin text,
  p_downtime integer DEFAULT 0,
  p_commentaire text DEFAULT NULL::text
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_pm public.pm_programmees%rowtype;
  v_equipment public.org_equipment%rowtype;
  v_id bigint;
  v_role text;
  v_technicien_normalise text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentification requise' USING errcode='42501';
  END IF;

  SELECT * INTO v_pm FROM public.pm_programmees WHERE id = p_pm_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'PM introuvable'; END IF;

  IF NOT private.has_company_role(
    v_pm.company_id,
    ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']
  ) THEN
    RAISE EXCEPTION 'Accès refusé' USING errcode='42501';
  END IF;

  SELECT cm.role INTO v_role
  FROM public.company_members cm
  WHERE cm.company_id = v_pm.company_id
    AND cm.user_id = auth.uid()
    AND cm.is_active;
  IF v_role IS NULL THEN
    RAISE EXCEPTION 'Adhésion active requise' USING errcode='42501';
  END IF;

  -- Validate only new completions; historical pm_realisees rows are untouched.
  v_technicien_normalise := upper(regexp_replace(btrim(coalesce(p_technicien, '')), '\s+', ' ', 'g'));
  IF v_technicien_normalise = '' OR NOT EXISTS (
    SELECT 1 FROM public.effectif e
    WHERE e.company_id = v_pm.company_id
      AND e.actif IS TRUE
      AND upper(regexp_replace(
        btrim(concat_ws(' ', nullif(btrim(e.nom), ''), nullif(btrim(e.prenom), ''))),
        '\s+', ' ', 'g'
      )) = v_technicien_normalise
  ) THEN
    RAISE EXCEPTION 'Technicien invalide : sélectionnez un membre actif de l’effectif de cette société'
      USING errcode='23514';
  END IF;

  IF v_role IN ('shift_leader','technician') THEN
    IF v_pm.equipment_id IS NULL THEN
      RAISE EXCEPTION 'Équipement non défini : accès PM refusé' USING errcode='42501';
    END IF;
    SELECT * INTO v_equipment
    FROM public.org_equipment e
    WHERE e.id = v_pm.equipment_id AND e.company_id = v_pm.company_id AND e.is_active;
    IF NOT FOUND OR NOT (
      private.has_user_permission(v_pm.company_id,'equipment',v_pm.equipment_id,'edit')
      OR (v_equipment.unit_id IS NOT NULL AND private.has_user_permission(v_pm.company_id,'unit',v_equipment.unit_id,'edit'))
      OR (v_equipment.service_id IS NOT NULL AND private.has_user_permission(v_pm.company_id,'service',v_equipment.service_id,'edit'))
      OR (v_equipment.department_id IS NOT NULL AND private.has_user_permission(v_pm.company_id,'department',v_equipment.department_id,'edit'))
      OR (v_equipment.site_id IS NOT NULL AND private.has_user_permission(v_pm.company_id,'site',v_equipment.site_id,'edit'))
    ) THEN
      RAISE EXCEPTION 'PM hors de votre affectation : droit de modification requis' USING errcode='42501';
    END IF;
  END IF;

  IF v_pm.statut='Réalisée' OR EXISTS(
    SELECT 1 FROM public.pm_realisees r
    WHERE r.company_id=v_pm.company_id AND r.id_pm_prog=v_pm.id
  ) THEN
    RAISE EXCEPTION 'Cette maintenance préventive a déjà été réalisée' USING errcode='23505';
  END IF;

  IF nullif(btrim(coalesce(p_date_debut,'')),'') IS NULL
     OR nullif(btrim(coalesce(p_date_fin,'')),'') IS NULL THEN
    RAISE EXCEPTION 'Les dates de début et de fin sont obligatoires' USING errcode='22007';
  END IF;
  IF p_date_fin::timestamp < p_date_debut::timestamp THEN
    RAISE EXCEPTION 'La date de fin doit être postérieure à la date de début' USING errcode='22007';
  END IF;

  INSERT INTO public.pm_realisees(
    company_id,uuid,id_pm_prog,equipment_id,machine_tag,machine_designation,unite,
    date_prevue,date_debut,date_fin,downtime,technicien,ponctualite,commentaire,statut,date_creation,source
  ) VALUES (
    v_pm.company_id,gen_random_uuid()::text,v_pm.id,v_pm.equipment_id,v_pm.machine_tag,v_pm.machine_designation,v_pm.unite,
    v_pm.date_prevue,p_date_debut,p_date_fin,greatest(coalesce(p_downtime,0),0),btrim(p_technicien),
    CASE WHEN p_date_fin::date <= (v_pm.date_prevue::date+v_pm.tolerance_jours) THEN 'À l''heure' ELSE 'En retard' END,
    p_commentaire,'Réalisée',pg_catalog.to_char(pg_catalog.now(),'YYYY-MM-DD HH24:MI:SS'),'sophal-gmao'
  ) RETURNING id INTO v_id;

  UPDATE public.pm_programmees
  SET statut='Réalisée',date_modification=pg_catalog.to_char(pg_catalog.now(),'YYYY-MM-DD HH24:MI:SS')
  WHERE id=p_pm_id AND company_id=v_pm.company_id;
  RETURN v_id;
END;
$function$;