-- Route new spare-part request notifications to managers and supervisors assigned to the request scope.
CREATE OR REPLACE FUNCTION public.create_spare_part_issue_request_legacy(p_company_id uuid, p_request_number text, p_lines jsonb, p_requested_for text DEFAULT NULL::text, p_department text DEFAULT NULL::text, p_work_order_reference text DEFAULT NULL::text, p_equipment_tag text DEFAULT NULL::text, p_priority text DEFAULT 'normal'::text, p_required_date date DEFAULT NULL::date, p_justification text DEFAULT NULL::text, p_site_id uuid DEFAULT NULL::uuid, p_unit_id uuid DEFAULT NULL::uuid, p_service_id uuid DEFAULT NULL::uuid, p_department_id uuid DEFAULT NULL::uuid, p_equipment_id uuid DEFAULT NULL::uuid, p_requested_for_user_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_id uuid;
  v_line jsonb;
  v_product uuid;
  v_qty numeric;
  v_wh uuid;
  v_recipient record;
  v_requester_name text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.has_company_access(p_company_id) THEN
    RAISE EXCEPTION 'Accès refusé' USING errcode = '42501';
  END IF;
  IF NOT private.has_module_permission(p_company_id, ARRAY['requests','spareParts','engRequests'], 'create') THEN
    RAISE EXCEPTION 'Droit de création de demande requis' USING errcode = '42501';
  END IF;
  IF NOT private.can_access_spare_part_scope(
    p_company_id,p_site_id,p_unit_id,p_service_id,p_department_id,p_equipment_id,'create'
  ) THEN
    RAISE EXCEPTION 'La demande est hors de votre affectation organisationnelle' USING errcode = '42501';
  END IF;
  IF p_requested_for_user_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Le demandeur doit être l’utilisateur connecté' USING errcode = '42501';
  END IF;

  SELECT COALESCE(
    NULLIF(BTRIM(u.raw_user_meta_data->>'full_name'),''),
    NULLIF(BTRIM(u.raw_user_meta_data->>'name'),''),
    NULLIF(BTRIM(u.email),''),
    'Utilisateur'
  )
  INTO v_requester_name
  FROM auth.users u
  WHERE u.id = auth.uid();
  v_requester_name := COALESCE(v_requester_name,'Utilisateur');

  IF NULLIF(BTRIM(p_request_number),'') IS NULL
     OR jsonb_typeof(p_lines) <> 'array'
     OR jsonb_array_length(p_lines) = 0 THEN
    RAISE EXCEPTION 'Demande invalide';
  END IF;
  IF p_priority NOT IN ('low','normal','high','urgent') THEN
    RAISE EXCEPTION 'Priorité invalide';
  END IF;
  IF p_site_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_sites
    WHERE id=p_site_id AND company_id=p_company_id AND is_active
  ) THEN RAISE EXCEPTION 'Site invalide'; END IF;
  IF p_service_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_services
    WHERE id=p_service_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
  ) THEN RAISE EXCEPTION 'Service hors du site sélectionné'; END IF;
  IF p_department_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_departments
    WHERE id=p_department_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
      AND (p_service_id IS NULL OR service_id=p_service_id)
  ) THEN RAISE EXCEPTION 'Département hors du service sélectionné'; END IF;
  IF p_unit_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_units
    WHERE id=p_unit_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
      AND (p_service_id IS NULL OR service_id=p_service_id)
      AND (p_department_id IS NULL OR department_id=p_department_id)
  ) THEN RAISE EXCEPTION 'Unité hors de l’affectation sélectionnée'; END IF;
  IF p_equipment_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_equipment
    WHERE id=p_equipment_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
      AND (p_service_id IS NULL OR service_id=p_service_id)
      AND (p_department_id IS NULL OR department_id=p_department_id)
      AND (p_unit_id IS NULL OR unit_id=p_unit_id)
  ) THEN RAISE EXCEPTION 'Équipement hors de l’affectation sélectionnée'; END IF;
  IF NOT private.has_company_access(p_company_id,ARRAY['owner','admin']) AND p_unit_id IS NULL THEN
    RAISE EXCEPTION 'Sélectionnez une unité autorisée pour la demande' USING errcode='42501';
  END IF;

  INSERT INTO public.spare_part_requests(
    company_id,request_number,requested_by,requested_for,requested_for_user_id,
    department,work_order_reference,equipment_tag,priority,required_date,justification,
    site_id,unit_id,service_id,department_id,equipment_id
  )
  VALUES(
    p_company_id,BTRIM(p_request_number),auth.uid(),v_requester_name,auth.uid(),
    NULLIF(BTRIM(p_department),''),NULLIF(BTRIM(p_work_order_reference),''),
    NULLIF(BTRIM(p_equipment_tag),''),p_priority,p_required_date,p_justification,
    p_site_id,p_unit_id,p_service_id,p_department_id,p_equipment_id
  )
  RETURNING id INTO v_id;

  FOR v_line IN SELECT value FROM jsonb_array_elements(p_lines) LOOP
    v_product := (v_line->>'product_id')::uuid;
    v_qty := (v_line->>'quantity')::numeric;
    v_wh := NULLIF(v_line->>'warehouse_id','')::uuid;
    IF v_qty <= 0 OR NOT EXISTS (
      SELECT 1 FROM public.products p
      WHERE p.id=v_product AND p.company_id=p_company_id AND p.is_active
    ) THEN RAISE EXCEPTION 'Ligne de demande invalide'; END IF;
    IF NOT private.has_company_access(p_company_id,ARRAY['owner','admin']) AND NOT EXISTS (
      SELECT 1
      FROM public.spare_part_unit_assignments a
      JOIN public.org_units u ON u.company_id=a.company_id AND u.id=a.unit_id
      WHERE a.company_id=p_company_id AND a.product_id=v_product AND a.unit_id=p_unit_id
        AND private.can_access_spare_part_scope(p_company_id,u.site_id,u.id,u.service_id,NULL,NULL,'view')
    ) THEN
      RAISE EXCEPTION 'Cette pièce n’est pas affectée à l’unité sélectionnée' USING errcode='42501';
    END IF;
    IF NOT private.can_access_product(p_company_id,v_product,'view') THEN
      RAISE EXCEPTION 'Article hors de votre affectation' USING errcode='42501';
    END IF;
    IF v_wh IS NOT NULL AND (
      NOT EXISTS (SELECT 1 FROM public.warehouses w WHERE w.id=v_wh AND w.company_id=p_company_id AND w.is_active)
      OR NOT private.can_access_warehouse(p_company_id,v_wh,'view')
    ) THEN RAISE EXCEPTION 'Entrepôt hors de votre affectation'; END IF;

    INSERT INTO public.spare_part_request_items(
      company_id,request_id,product_id,warehouse_id,requested_quantity,notes
    )
    VALUES(p_company_id,v_id,v_product,v_wh,v_qty,NULLIF(v_line->>'notes',''));
  END LOOP;

  FOR v_recipient IN
    SELECT DISTINCT cm.user_id
    FROM public.company_members cm
    WHERE cm.company_id=p_company_id
      AND cm.is_active
      AND cm.user_id<>auth.uid()
      AND (
        cm.role IN ('owner','admin')
        OR (
          cm.role IN ('director','manager','supervisor')
          AND EXISTS (
            SELECT 1
            FROM public.user_scope_assignments manager_scope
            WHERE manager_scope.company_id=p_company_id
              AND manager_scope.user_id=cm.user_id
              AND (manager_scope.can_view OR manager_scope.can_approve)
              AND (
                (manager_scope.scope_type='site' AND manager_scope.scope_id=p_site_id)
                OR (manager_scope.scope_type='service' AND manager_scope.scope_id=p_service_id)
                OR (manager_scope.scope_type='department' AND manager_scope.scope_id=p_department_id)
                OR (manager_scope.scope_type='unit' AND manager_scope.scope_id=p_unit_id)
                OR (manager_scope.scope_type='equipment' AND manager_scope.scope_id=p_equipment_id)
              )
          )
          AND EXISTS (
            SELECT 1 FROM public.user_module_permissions mp
            WHERE mp.company_id=p_company_id AND mp.user_id=cm.user_id
              AND mp.module_key IN ('requests','spareParts','engRequests') AND mp.can_view
          )
        )
        OR (
          EXISTS (
            SELECT 1 FROM public.user_scope_assignments usa
            WHERE usa.company_id=p_company_id AND usa.user_id=cm.user_id AND usa.can_approve
              AND (
                (usa.scope_type='site' AND usa.scope_id=p_site_id)
                OR (usa.scope_type='service' AND usa.scope_id=p_service_id)
                OR (usa.scope_type='department' AND usa.scope_id=p_department_id)
                OR (usa.scope_type='unit' AND usa.scope_id=p_unit_id)
                OR (usa.scope_type='equipment' AND usa.scope_id=p_equipment_id)
                OR (
                  usa.scope_type='warehouse'
                  AND EXISTS (
                    SELECT 1 FROM public.spare_part_request_items i
                    WHERE i.company_id=p_company_id AND i.request_id=v_id
                      AND i.warehouse_id=usa.scope_id
                  )
                )
              )
          )
          AND EXISTS (
            SELECT 1 FROM public.user_module_permissions mp
            WHERE mp.company_id=p_company_id AND mp.user_id=cm.user_id
              AND mp.module_key IN ('requests','spareParts','engRequests')
              AND mp.can_view AND mp.can_approve
          )
        )
      )
  LOOP
    INSERT INTO public.notifications(
      company_id,recipient_user_id,actor_user_id,notification_type,
      title,message,entity_type,entity_id
    )
    VALUES(
      p_company_id,v_recipient.user_id,auth.uid(),'spare_part_request_new',
      'Nouvelle demande de sortie de pièce',
      'Demande '||BTRIM(p_request_number)||' créée par '||v_requester_name||
      '. Merci de l’examiner. Approbation finale réservée au Responsable.',
      'spare_part_request',v_id
    );
  END LOOP;

  RETURN v_id;
END
$function$

