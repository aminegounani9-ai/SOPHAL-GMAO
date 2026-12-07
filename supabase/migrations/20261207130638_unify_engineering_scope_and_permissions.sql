
-- Unify Engineering authorization with the same user scope assignments used by Stock Pro.
-- All changes are policy/function-only; no operational rows are deleted or rewritten.

CREATE OR REPLACE FUNCTION private.has_scope_assignment(
  _company_id uuid, _permission text, _management_id uuid, _site_id uuid,
  _service_id uuid, _department_id uuid, _unit_id uuid, _equipment_id uuid, _warehouse_id uuid
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT private.has_company_access(_company_id, ARRAY['owner','admin'])
    OR EXISTS (
      SELECT 1 FROM public.user_scope_assignments a
      WHERE a.company_id = _company_id AND a.user_id = (SELECT auth.uid())
        AND CASE _permission
          WHEN 'view' THEN a.can_view WHEN 'create' THEN a.can_create
          WHEN 'edit' THEN a.can_edit WHEN 'delete' THEN a.can_delete
          WHEN 'approve' THEN a.can_approve WHEN 'issue' THEN a.can_issue
          WHEN 'receive' THEN a.can_receive WHEN 'transfer' THEN a.can_transfer
          WHEN 'inventory' THEN a.can_inventory ELSE false END
        AND (
          (a.scope_type='management' AND a.scope_id=_management_id)
          OR (a.scope_type='site' AND a.scope_id=_site_id)
          OR (a.scope_type='service' AND a.scope_id=_service_id)
          OR (a.scope_type='department' AND a.scope_id=_department_id)
          OR (a.scope_type='unit' AND a.scope_id=_unit_id)
          OR (a.scope_type='equipment' AND a.scope_id=_equipment_id)
          OR (a.scope_type='warehouse' AND a.scope_id=_warehouse_id)
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_unit(_company_id uuid, _unit_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT private.has_company_access(_company_id, ARRAY['owner','admin'])
    OR EXISTS (
      SELECT 1
      FROM public.org_units u
      LEFT JOIN public.org_services sv ON sv.company_id=u.company_id AND sv.id=u.service_id
      LEFT JOIN public.org_sites st ON st.company_id=u.company_id AND st.id=u.site_id
      WHERE u.company_id=_company_id AND u.id=_unit_id
        AND private.has_scope_assignment(
          _company_id,'view',st.management_id,u.site_id,
          COALESCE(u.service_id,sv.id),u.department_id,u.id,NULL,NULL
        )
    )
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id=_company_id AND e.unit_id=_unit_id
        AND private.can_view_org_equipment(_company_id,e.id)
    )
    OR EXISTS (
      SELECT 1 FROM public.warehouses w
      WHERE w.company_id=_company_id AND w.unit_id=_unit_id
        AND private.can_access_warehouse(_company_id,w.id,'view')
    );
$function$;

-- Engineering equipment must be readable from Engineering modules as well as Stock modules,
-- while remaining limited to the user's assigned organizational scope.
DROP POLICY IF EXISTS org_equipment_member_read ON public.org_equipment;
CREATE POLICY org_equipment_member_read ON public.org_equipment
FOR SELECT TO authenticated
USING (
  private.has_module_permission(
    company_id,
    ARRAY[
      'equipment','spareParts','requests','projects','warehouses','stock','inventory','transfers','locations','lots','reports',
      'engDashboard','engBreakdowns','engBreakdownList','engStats','engPm','engOperating','engParts','engRequests','engSop','engSettings'
    ],
    'view'
  )
  AND private.can_view_org_equipment(company_id,id)
);

-- Breakdowns / work orders.
DROP POLICY IF EXISTS pannes_read_member ON public.pannes;
CREATE POLICY pannes_read_scoped ON public.pannes
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engBreakdowns','engBreakdownList','engDashboard','engStats'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND NULLIF(BTRIM(machine),'') IS NOT NULL
        AND private.can_access_equipment_tag(company_id,machine,'view'))
  )
);
DROP POLICY IF EXISTS pannes_write_maintenance ON public.pannes;
CREATE POLICY pannes_write_maintenance ON public.pannes
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'create')
  AND NULLIF(BTRIM(machine),'') IS NOT NULL
  AND private.can_access_equipment_tag(company_id,machine,'create')
  AND (equipment_id IS NULL OR EXISTS (
    SELECT 1 FROM public.org_equipment e
    WHERE e.company_id=pannes.company_id AND e.id=pannes.equipment_id AND e.equipment_tag=pannes.machine
  ))
);
DROP POLICY IF EXISTS pannes_update_maintenance ON public.pannes;
CREATE POLICY pannes_update_maintenance ON public.pannes
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
  AND (equipment_id IS NULL OR EXISTS (
    SELECT 1 FROM public.org_equipment e
    WHERE e.company_id=pannes.company_id AND e.id=pannes.equipment_id AND e.equipment_tag=pannes.machine
  ))
);
DROP POLICY IF EXISTS pannes_delete_manager ON public.pannes;
CREATE POLICY pannes_delete_manager ON public.pannes
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'delete')
  AND private.can_access_equipment_tag(company_id,machine,'delete')
);

-- Planned preventive maintenance.
DROP POLICY IF EXISTS pm_programmees_read_member ON public.pm_programmees;
CREATE POLICY pm_programmees_read_scoped ON public.pm_programmees
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm','engDashboard','engStats'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND NULLIF(BTRIM(machine_tag),'') IS NOT NULL
        AND private.can_access_equipment_tag(company_id,machine_tag,'view'))
  )
);
DROP POLICY IF EXISTS pm_programmees_insert_planner ON public.pm_programmees;
CREATE POLICY pm_programmees_insert_planner ON public.pm_programmees
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engPm'],'create')
  AND NULLIF(BTRIM(machine_tag),'') IS NOT NULL
  AND private.can_access_equipment_tag(company_id,machine_tag,'create')
);
DROP POLICY IF EXISTS pm_programmees_update_planner ON public.pm_programmees;
CREATE POLICY pm_programmees_update_planner ON public.pm_programmees
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm'],'edit')
  AND private.can_access_equipment_tag(company_id,machine_tag,'edit')
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engPm'],'edit')
  AND private.can_access_equipment_tag(company_id,machine_tag,'edit')
);
DROP POLICY IF EXISTS pm_programmees_delete_manager ON public.pm_programmees;
CREATE POLICY pm_programmees_delete_manager ON public.pm_programmees
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm'],'delete')
  AND private.can_access_equipment_tag(company_id,machine_tag,'delete')
);

-- Completed PM history.
DROP POLICY IF EXISTS pm_realisees_read_member ON public.pm_realisees;
CREATE POLICY pm_realisees_read_scoped ON public.pm_realisees
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm','engDashboard','engStats'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND NULLIF(BTRIM(machine_tag),'') IS NOT NULL
        AND private.can_access_equipment_tag(company_id,machine_tag,'view'))
  )
);
DROP POLICY IF EXISTS pm_realisees_update_scoped ON public.pm_realisees;
CREATE POLICY pm_realisees_update_scoped ON public.pm_realisees
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm'],'edit')
  AND private.can_access_equipment_tag(company_id,machine_tag,'edit')
  AND EXISTS (SELECT 1 FROM public.pm_programmees p
    WHERE p.company_id=pm_realisees.company_id AND p.id=pm_realisees.id_pm_prog
      AND p.equipment_id IS NOT DISTINCT FROM pm_realisees.equipment_id)
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engPm'],'edit')
  AND private.can_access_equipment_tag(company_id,machine_tag,'edit')
  AND EXISTS (SELECT 1 FROM public.pm_programmees p
    WHERE p.company_id=pm_realisees.company_id AND p.id=pm_realisees.id_pm_prog
      AND p.equipment_id IS NOT DISTINCT FROM pm_realisees.equipment_id)
);
DROP POLICY IF EXISTS pm_realisees_delete_scoped ON public.pm_realisees;
CREATE POLICY pm_realisees_delete_scoped ON public.pm_realisees
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm'],'delete')
  AND private.can_access_equipment_tag(company_id,machine_tag,'delete')
  AND EXISTS (SELECT 1 FROM public.pm_programmees p
    WHERE p.company_id=pm_realisees.company_id AND p.id=pm_realisees.id_pm_prog
      AND p.equipment_id IS NOT DISTINCT FROM pm_realisees.equipment_id)
);

-- Operating time.
DROP POLICY IF EXISTS operating_time_read_member ON public.operating_time;
CREATE POLICY operating_time_read_scoped ON public.operating_time
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engOperating','engDashboard','engStats'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND NULLIF(BTRIM(machine),'') IS NOT NULL
        AND private.can_access_equipment_tag(company_id,machine,'view'))
  )
);
DROP POLICY IF EXISTS operating_time_insert_maintenance ON public.operating_time;
CREATE POLICY operating_time_insert_maintenance ON public.operating_time
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engOperating'],'create')
  AND private.can_access_equipment_tag(company_id,machine,'create')
);
DROP POLICY IF EXISTS operating_time_update_maintenance ON public.operating_time;
CREATE POLICY operating_time_update_maintenance ON public.operating_time
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engOperating'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engOperating'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
);
DROP POLICY IF EXISTS operating_time_delete_manager ON public.operating_time;
CREATE POLICY operating_time_delete_manager ON public.operating_time
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engOperating'],'delete')
  AND private.can_access_equipment_tag(company_id,machine,'delete')
);

-- Equipment / technical-part compatibility.
DROP POLICY IF EXISTS machine_pieces_read_member ON public.machine_pieces;
CREATE POLICY machine_pieces_read_scoped ON public.machine_pieces
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND private.can_access_equipment_tag(company_id,machine,'view'))
  )
);
DROP POLICY IF EXISTS machine_pieces_insert_scoped ON public.machine_pieces;
CREATE POLICY machine_pieces_insert_scoped ON public.machine_pieces
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engParts'],'create')
  AND private.can_access_equipment_tag(company_id,machine,'create')
  AND EXISTS (SELECT 1 FROM public.org_equipment e
    WHERE e.company_id=machine_pieces.company_id AND e.id=machine_pieces.equipment_id AND e.equipment_tag=machine_pieces.machine)
  AND EXISTS (SELECT 1 FROM public.engineering_part_refs p
    WHERE p.company_id=machine_pieces.company_id AND p.id=machine_pieces.piece_id)
);
DROP POLICY IF EXISTS machine_pieces_update_scoped ON public.machine_pieces;
CREATE POLICY machine_pieces_update_scoped ON public.machine_pieces
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engParts'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
  AND EXISTS (SELECT 1 FROM public.org_equipment e
    WHERE e.company_id=machine_pieces.company_id AND e.id=machine_pieces.equipment_id AND e.equipment_tag=machine_pieces.machine)
  AND EXISTS (SELECT 1 FROM public.engineering_part_refs p
    WHERE p.company_id=machine_pieces.company_id AND p.id=machine_pieces.piece_id)
);
DROP POLICY IF EXISTS machine_pieces_delete_scoped ON public.machine_pieces;
CREATE POLICY machine_pieces_delete_scoped ON public.machine_pieces
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts'],'delete')
  AND private.can_access_equipment_tag(company_id,machine,'delete')
);

-- Parts actually consumed on a work order.
DROP POLICY IF EXISTS panne_pieces_read_member ON public.panne_pieces;
CREATE POLICY panne_pieces_read_scoped ON public.panne_pieces
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engBreakdowns','engBreakdownList','engParts'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND private.can_access_equipment_tag(company_id,machine,'view'))
  )
  AND EXISTS (SELECT 1 FROM public.pannes p
    WHERE p.company_id=panne_pieces.company_id AND p.id=panne_pieces.panne_id
      AND p.equipment_id IS NOT DISTINCT FROM panne_pieces.equipment_id)
);
DROP POLICY IF EXISTS panne_pieces_write_maintenance ON public.panne_pieces;
CREATE POLICY panne_pieces_write_maintenance ON public.panne_pieces
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'create')
  AND private.can_access_equipment_tag(company_id,machine,'create')
  AND EXISTS (SELECT 1 FROM public.pannes p
    WHERE p.id=panne_pieces.panne_id AND p.company_id=panne_pieces.company_id
      AND p.equipment_id IS NOT DISTINCT FROM panne_pieces.equipment_id)
);
DROP POLICY IF EXISTS panne_pieces_update_maintenance ON public.panne_pieces;
CREATE POLICY panne_pieces_update_maintenance ON public.panne_pieces
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'edit')
  AND private.can_access_equipment_tag(company_id,machine,'edit')
  AND EXISTS (SELECT 1 FROM public.pannes p
    WHERE p.id=panne_pieces.panne_id AND p.company_id=panne_pieces.company_id
      AND p.equipment_id IS NOT DISTINCT FROM panne_pieces.equipment_id)
);
DROP POLICY IF EXISTS panne_pieces_delete_manager ON public.panne_pieces;
CREATE POLICY panne_pieces_delete_manager ON public.panne_pieces
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engBreakdowns'],'delete')
  AND private.can_access_equipment_tag(company_id,machine,'delete')
);

-- Technical spare-part references: only if the part is linked to an accessible machine
-- or to a stock product already visible in the user's assigned unit.
DROP POLICY IF EXISTS engineering_part_refs_read_member ON public.engineering_part_refs;
CREATE POLICY engineering_part_refs_read_scoped ON public.engineering_part_refs
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts','engBreakdowns','engPm','engRequests'],'view')
  AND (
    private.has_company_access(company_id,ARRAY['owner','admin'])
    OR (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'view'))
    OR EXISTS (SELECT 1 FROM public.machine_pieces mp
      WHERE mp.company_id=engineering_part_refs.company_id
        AND mp.piece_id=engineering_part_refs.id
        AND (
          (mp.equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,mp.equipment_id))
          OR (mp.equipment_id IS NULL AND private.can_access_equipment_tag(company_id,mp.machine,'view'))
        ))
  )
);

-- SOPs are global only when no machine/unit is specified; otherwise unit-scoped.
DROP POLICY IF EXISTS sop_read_member ON public.sop;
CREATE POLICY sop_read_scoped ON public.sop
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop','engSettings','engPm'],'view')
  AND (
    private.has_company_access(company_id,ARRAY['owner','admin'])
    OR (
      NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'view')
    )
    OR (
      NULLIF(BTRIM(unite),'') IS NOT NULL
      AND EXISTS (SELECT 1 FROM public.org_units u
        WHERE u.company_id=sop.company_id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
          )
          AND private.can_view_org_unit(u.company_id,u.id))
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'view')
    )
  )
);

-- A work-order link is visible only when the related WO is in the user's scope.
DROP POLICY IF EXISTS engineering_stock_work_order_links_read ON public.engineering_stock_work_order_links;
CREATE POLICY engineering_stock_work_order_links_read_scoped ON public.engineering_stock_work_order_links
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engRequests','engBreakdowns','engBreakdownList'],'view')
  AND EXISTS (SELECT 1 FROM public.pannes p
    WHERE p.company_id=engineering_stock_work_order_links.company_id
      AND p.id=engineering_stock_work_order_links.panne_id
      AND (
        (p.equipment_id IS NOT NULL AND private.can_view_org_equipment(p.company_id,p.equipment_id))
        OR (p.equipment_id IS NULL AND private.can_access_equipment_tag(p.company_id,p.machine,'view'))
      ))
);

-- Engineering can read product identities for parts assigned to its accessible units.
DROP POLICY IF EXISTS products_read_scoped ON public.products;
CREATE POLICY products_read_scoped ON public.products
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['products','spareParts','stock','requests','inventory','transfers','equipment','reports','lots','engParts','engRequests'],'view')
  AND private.can_access_product(company_id,id,'view')
);

-- The Engineering request tab may read a request in-scope without granting the whole Stock Requests module.
CREATE OR REPLACE FUNCTION private.can_access_spare_request(
  _company_id uuid, _request_id uuid, _permission text DEFAULT 'view'
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.spare_part_requests r
    WHERE r.id=_request_id AND r.company_id=_company_id
      AND (
        private.has_module_permission(_company_id,ARRAY['requests','spareParts'],_permission)
        OR (_permission='view' AND private.has_module_permission(_company_id,ARRAY['engRequests'],'view'))
      )
      AND (
        private.has_company_access(_company_id,ARRAY['owner','admin'])
        OR (
          _permission='approve'
          AND private.has_company_access(_company_id,ARRAY['director','manager','supervisor'])
          AND (
            private.has_company_access(_company_id,ARRAY['director'])
            OR EXISTS (SELECT 1 FROM public.company_members requester
              WHERE requester.company_id=r.company_id AND requester.user_id=r.requested_by
                AND requester.is_active AND requester.role IN ('shift_leader','technician'))
          )
          AND (
            private.can_access_spare_part_scope(r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,'view')
            OR EXISTS (SELECT 1 FROM public.spare_part_request_items i
              WHERE i.company_id=r.company_id AND i.request_id=r.id AND i.warehouse_id IS NOT NULL
                AND private.can_access_warehouse(i.company_id,i.warehouse_id,'view'))
          )
        )
        OR (
          _permission='view'
          AND (
            r.requested_by=(SELECT auth.uid())
            OR (
              private.can_access_spare_part_scope(r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,'view')
              AND EXISTS (
                SELECT 1 FROM public.spare_part_request_items i
                JOIN public.spare_part_unit_assignments a
                  ON a.company_id=i.company_id AND a.product_id=i.product_id AND a.unit_id=r.unit_id
                WHERE i.company_id=r.company_id AND i.request_id=r.id
              )
            )
          )
        )
        OR (
          _permission NOT IN ('approve','view')
          AND private.can_access_spare_part_scope(r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,_permission)
        )
        OR (
          _permission NOT IN ('approve','view')
          AND EXISTS (SELECT 1 FROM public.spare_part_request_items i
            WHERE i.company_id=r.company_id AND i.request_id=r.id AND i.warehouse_id IS NOT NULL
              AND private.can_access_warehouse(i.company_id,i.warehouse_id,_permission))
        )
      )
  );
$function$;

-- Completing a PM must use the same Engineering module permission and unit scope as reading/editing it.
CREATE OR REPLACE FUNCTION public.complete_engineering_pm(
  p_pm_id bigint, p_technicien text, p_date_debut text, p_date_fin text,
  p_downtime integer DEFAULT 0, p_commentaire text DEFAULT NULL
) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_pm public.pm_programmees%ROWTYPE;
  v_id bigint;
  v_role text;
  v_technicien_normalise text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentification requise' USING errcode='42501';
  END IF;

  SELECT * INTO v_pm FROM public.pm_programmees WHERE id=p_pm_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'PM introuvable'; END IF;

  IF NOT private.has_module_permission(v_pm.company_id,ARRAY['engPm'],'edit')
     OR NOT private.can_access_equipment_tag(v_pm.company_id,v_pm.machine_tag,'edit') THEN
    RAISE EXCEPTION 'Accès refusé : permission Engineering PM ou affectation unité manquante'
      USING errcode='42501';
  END IF;

  SELECT cm.role INTO v_role FROM public.company_members cm
  WHERE cm.company_id=v_pm.company_id AND cm.user_id=auth.uid() AND cm.is_active;
  IF v_role IS NULL THEN RAISE EXCEPTION 'Adhésion active requise' USING errcode='42501'; END IF;

  v_technicien_normalise := upper(regexp_replace(btrim(coalesce(p_technicien,'')),'\s+',' ','g'));
  IF v_technicien_normalise='' OR NOT EXISTS (
    SELECT 1 FROM public.effectif e
    WHERE e.company_id=v_pm.company_id AND e.actif IS TRUE
      AND upper(regexp_replace(btrim(concat_ws(' ',nullif(btrim(e.nom),''),nullif(btrim(e.prenom),''))),'\s+',' ','g'))=v_technicien_normalise
  ) THEN
    RAISE EXCEPTION 'Technicien invalide : sélectionnez un membre actif de l’effectif de cette société'
      USING errcode='23514';
  END IF;

  IF v_pm.statut='Réalisée' OR EXISTS (
    SELECT 1 FROM public.pm_realisees r WHERE r.company_id=v_pm.company_id AND r.id_pm_prog=v_pm.id
  ) THEN RAISE EXCEPTION 'Cette maintenance préventive a déjà été réalisée' USING errcode='23505'; END IF;

  IF NULLIF(BTRIM(COALESCE(p_date_debut,'')),'') IS NULL
     OR NULLIF(BTRIM(COALESCE(p_date_fin,'')),'') IS NULL THEN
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
    p_commentaire,'Réalisée',to_char(now(),'YYYY-MM-DD HH24:MI:SS'),'sophal-gmao'
  ) RETURNING id INTO v_id;

  UPDATE public.pm_programmees
  SET statut='Réalisée',date_modification=to_char(now(),'YYYY-MM-DD HH24:MI:SS')
  WHERE id=p_pm_id AND company_id=v_pm.company_id;

  RETURN v_id;
END;
$function$;

NOTIFY pgrst,'reload schema';

