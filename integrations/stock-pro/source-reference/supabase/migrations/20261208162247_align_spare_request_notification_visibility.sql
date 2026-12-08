-- Align request notification visibility with scoped approver and warehouse permissions.
CREATE OR REPLACE FUNCTION private.can_access_spare_request(_company_id uuid, _request_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.spare_part_requests r
    WHERE r.id = _request_id
      AND r.company_id = _company_id
      AND private.has_module_permission(_company_id, ARRAY['requests','spareParts','engRequests'], _permission)
      AND (
        private.has_company_access(_company_id, ARRAY['owner','admin'])
        OR (
          _permission = 'approve'
          AND private.has_company_access(_company_id, ARRAY['director','manager','supervisor'])
          AND (
            private.has_company_access(_company_id, ARRAY['director'])
            OR EXISTS (
              SELECT 1
              FROM public.company_members requester
              WHERE requester.company_id = r.company_id
                AND requester.user_id = r.requested_by
                AND requester.is_active
                AND requester.role IN ('shift_leader','technician')
            )
          )
          AND (
            private.can_access_spare_part_scope(
              r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,'view'
            )
            OR EXISTS (
              SELECT 1
              FROM public.spare_part_request_items i
              WHERE i.company_id = r.company_id
                AND i.request_id = r.id
                AND i.warehouse_id IS NOT NULL
                AND private.can_access_warehouse(i.company_id,i.warehouse_id,'view')
            )
          )
        )
        OR (
          _permission = 'view'
          AND (
            r.requested_by = (SELECT auth.uid())
            OR private.can_access_spare_part_scope(
              r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,'view'
            )
            OR (
              (
                EXISTS (
                  SELECT 1
                  FROM public.spare_part_request_items i
                  JOIN public.warehouse_user_access wa
                    ON wa.company_id = i.company_id
                   AND wa.warehouse_id = i.warehouse_id
                   AND wa.user_id = (SELECT auth.uid())
                   AND (wa.can_view OR wa.can_issue)
                  WHERE i.company_id = r.company_id
                    AND i.request_id = r.id
                    AND i.warehouse_id IS NOT NULL
                )
                OR EXISTS (
                  SELECT 1
                  FROM public.warehouse_unit_assignments wua
                  JOIN public.warehouse_user_access wa
                    ON wa.company_id = wua.company_id
                   AND wa.warehouse_id = wua.warehouse_id
                   AND wa.user_id = (SELECT auth.uid())
                   AND (wa.can_view OR wa.can_issue)
                  WHERE wua.company_id = r.company_id
                    AND wua.unit_id = r.unit_id
                )
                OR EXISTS (
                  SELECT 1
                  FROM public.warehouse_service_assignments wsa
                  JOIN public.warehouse_user_access wa
                    ON wa.company_id = wsa.company_id
                   AND wa.warehouse_id = wsa.warehouse_id
                   AND wa.user_id = (SELECT auth.uid())
                   AND (wa.can_view OR wa.can_issue)
                  WHERE wsa.company_id = r.company_id
                    AND wsa.service_id = r.service_id
                )
              )
            )
            OR EXISTS (
              SELECT 1
              FROM public.user_scope_assignments usa
              WHERE usa.company_id = r.company_id
                AND usa.user_id = (SELECT auth.uid())
                AND (usa.can_view OR usa.can_issue OR usa.can_approve)
                AND (
                  (usa.scope_type = 'site' AND usa.scope_id = r.site_id)
                  OR (usa.scope_type = 'service' AND usa.scope_id = r.service_id)
                  OR (usa.scope_type = 'unit' AND usa.scope_id = r.unit_id)
                  OR (usa.scope_type = 'department' AND usa.scope_id = r.department_id)
                  OR (usa.scope_type = 'equipment' AND usa.scope_id = r.equipment_id)
                  OR (
                    usa.scope_type = 'warehouse'
                    AND EXISTS (
                      SELECT 1 FROM public.spare_part_request_items i
                      WHERE i.company_id = r.company_id
                        AND i.request_id = r.id
                        AND i.warehouse_id = usa.scope_id
                    )
                  )
                )
            )
          )
        )
        OR (
          _permission NOT IN ('approve','view')
          AND private.can_access_spare_part_scope(
            r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,_permission
          )
        )
        OR (
          _permission NOT IN ('approve','view')
          AND EXISTS (
            SELECT 1
            FROM public.spare_part_request_items i
            WHERE i.company_id = r.company_id
              AND i.request_id = r.id
              AND i.warehouse_id IS NOT NULL
              AND private.can_access_warehouse(i.company_id,i.warehouse_id,_permission)
          )
        )
      )
  );
$function$


CREATE OR REPLACE FUNCTION public.process_spare_part_request(p_company_id uuid, p_request_id uuid, p_action text, p_rejection_reason text DEFAULT NULL::text, p_issue_lines jsonb DEFAULT '[]'::jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_req public.spare_part_requests%ROWTYPE;
  v_item record;
  v_line jsonb;
  v_qty numeric;
  v_total boolean;
  v_wh uuid;
  v_actor_name text;
  v_recipient record;
  v_notice_type text;
  v_notice_title text;
  v_notice_message text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.has_company_access(p_company_id) THEN
    RAISE EXCEPTION 'Accès refusé' USING errcode='42501';
  END IF;

  SELECT * INTO v_req
  FROM public.spare_part_requests
  WHERE id=p_request_id AND company_id=p_company_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Demande introuvable'; END IF;

  SELECT COALESCE(
    NULLIF(BTRIM(u.raw_user_meta_data->>'full_name'),''),
    NULLIF(BTRIM(u.raw_user_meta_data->>'name'),''),
    NULLIF(BTRIM(u.email),''),
    'Utilisateur'
  )
  INTO v_actor_name
  FROM auth.users u
  WHERE u.id=auth.uid();
  v_actor_name := COALESCE(v_actor_name,'Utilisateur');

  IF p_action IN ('approve','reject') THEN
    IF NOT private.can_access_spare_request(p_company_id,p_request_id,'approve') THEN
      RAISE EXCEPTION 'Approbation refusée : module ou affectation insuffisants' USING errcode='42501';
    END IF;
  ELSIF p_action='issue' THEN
    IF NOT private.can_access_spare_request(p_company_id,p_request_id,'issue') THEN
      RAISE EXCEPTION 'Droit de délivrance requis' USING errcode='42501';
    END IF;
  ELSE
    RAISE EXCEPTION 'Action inconnue';
  END IF;

  IF p_action='approve' THEN
    IF v_req.status<>'submitted' THEN RAISE EXCEPTION 'La demande ne peut plus être approuvée'; END IF;
    UPDATE public.spare_part_request_items
    SET approved_quantity=requested_quantity
    WHERE request_id=p_request_id AND company_id=p_company_id;
    UPDATE public.spare_part_requests
    SET status='approved',reviewer_id=auth.uid(),reviewed_at=now(),updated_at=now()
    WHERE id=p_request_id AND company_id=p_company_id;

    FOR v_recipient IN
      SELECT DISTINCT cm.user_id
      FROM public.company_members cm
      WHERE cm.company_id=p_company_id
        AND cm.is_active
        AND cm.user_id NOT IN (auth.uid(),v_req.requested_by)
        AND (
          EXISTS (
            SELECT 1
            FROM public.user_scope_assignments usa
            WHERE usa.company_id=p_company_id
              AND usa.user_id=cm.user_id
              AND usa.can_issue
              AND (
                (usa.scope_type='site' AND usa.scope_id=v_req.site_id)
                OR (usa.scope_type='service' AND usa.scope_id=v_req.service_id)
                OR (usa.scope_type='unit' AND usa.scope_id=v_req.unit_id)
                OR (usa.scope_type='department' AND usa.scope_id=v_req.department_id)
                OR (usa.scope_type='equipment' AND usa.scope_id=v_req.equipment_id)
                OR (
                  usa.scope_type='warehouse'
                  AND EXISTS (
                    SELECT 1 FROM public.spare_part_request_items i
                    WHERE i.company_id=p_company_id AND i.request_id=p_request_id
                      AND i.warehouse_id=usa.scope_id
                  )
                )
              )
          )
          OR EXISTS (
            SELECT 1
            FROM public.warehouse_user_access wa
            WHERE wa.company_id=p_company_id
              AND wa.user_id=cm.user_id
              AND wa.can_issue
              AND (
                EXISTS (
                  SELECT 1 FROM public.spare_part_request_items i
                  WHERE i.company_id=p_company_id AND i.request_id=p_request_id
                    AND i.warehouse_id=wa.warehouse_id
                )
                OR EXISTS (
                  SELECT 1 FROM public.warehouse_unit_assignments wua
                  WHERE wua.company_id=p_company_id
                    AND wua.warehouse_id=wa.warehouse_id
                    AND wua.unit_id=v_req.unit_id
                )
                OR EXISTS (
                  SELECT 1 FROM public.warehouse_service_assignments wsa
                  WHERE wsa.company_id=p_company_id
                    AND wsa.warehouse_id=wa.warehouse_id
                    AND wsa.service_id=v_req.service_id
                )
              )
          )
        )
        AND EXISTS (
          SELECT 1 FROM public.user_module_permissions mp
          WHERE mp.company_id=p_company_id
            AND mp.user_id=cm.user_id
            AND mp.module_key IN ('requests','spareParts','engRequests')
            AND mp.can_view
        )
    LOOP
      INSERT INTO public.notifications(
        company_id,recipient_user_id,actor_user_id,notification_type,
        title,message,entity_type,entity_id
      )
      VALUES(
        p_company_id,v_recipient.user_id,auth.uid(),'spare_part_request_ready_for_issue',
        'Bon de sortie approuvé — préparation magasin',
        'La demande '||v_req.request_number||' de '||
        COALESCE(NULLIF(BTRIM(v_req.requested_for),''),'demandeur')||
        ' a été approuvée par '||v_actor_name||
        '. Préparez les pièces et confirmez la délivrance.',
        'spare_part_request',p_request_id
      );
    END LOOP;

  ELSIF p_action='reject' THEN
    IF v_req.status<>'submitted' THEN RAISE EXCEPTION 'La demande ne peut plus être rejetée'; END IF;
    IF NULLIF(BTRIM(p_rejection_reason),'') IS NULL THEN RAISE EXCEPTION 'Motif de refus obligatoire'; END IF;
    UPDATE public.spare_part_requests
    SET status='rejected',reviewer_id=auth.uid(),reviewed_at=now(),
        rejection_reason=p_rejection_reason,updated_at=now()
    WHERE id=p_request_id AND company_id=p_company_id;

  ELSIF p_action='issue' THEN
    IF v_req.status NOT IN ('approved','partially_issued')
       OR jsonb_typeof(p_issue_lines)<>'array'
       OR jsonb_array_length(p_issue_lines)=0 THEN
      RAISE EXCEPTION 'La demande doit être approuvée avant délivrance';
    END IF;

    FOR v_line IN SELECT value FROM jsonb_array_elements(p_issue_lines) LOOP
      SELECT * INTO v_item
      FROM public.spare_part_request_items
      WHERE id=(v_line->>'item_id')::uuid
        AND request_id=p_request_id
        AND company_id=p_company_id
      FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ligne introuvable'; END IF;

      v_qty := (v_line->>'quantity')::numeric;
      v_wh := COALESCE(NULLIF(v_line->>'warehouse_id','')::uuid,v_item.warehouse_id);

      IF v_qty<=0 OR v_item.issued_quantity+v_qty>v_item.approved_quantity THEN
        RAISE EXCEPTION 'Quantité délivrée invalide pour la ligne';
      END IF;
      IF v_wh IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.warehouses w
        WHERE w.id=v_wh AND w.company_id=p_company_id AND w.is_active
      ) THEN
        RAISE EXCEPTION 'Sélectionnez un entrepôt valide pour chaque pièce';
      END IF;
      IF NOT private.can_access_warehouse(p_company_id,v_wh,'issue') THEN
        RAISE EXCEPTION 'Vous ne disposez pas du droit de sortie sur cet entrepôt' USING errcode='42501';
      END IF;
      IF NOT private.can_access_product(p_company_id,v_item.product_id,'issue') THEN
        RAISE EXCEPTION 'Droit de sortie insuffisant sur cette pièce ou affectation hors périmètre' USING errcode='42501';
      END IF;

      PERFORM 1 FROM public.products
      WHERE id=v_item.product_id AND company_id=p_company_id
      FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Pièce introuvable'; END IF;

      IF (
        SELECT COALESCE(SUM(CASE
          WHEN movement_type IN ('opening','purchase','return_in','transfer_in','adjustment_in') THEN quantity
          WHEN movement_type IN ('sale','return_out','transfer_out','adjustment_out') THEN -quantity
          ELSE 0 END),0)
        FROM public.stock_movements
        WHERE company_id=p_company_id AND product_id=v_item.product_id AND warehouse_id=v_wh
      ) < v_qty THEN
        RAISE EXCEPTION 'Stock insuffisant pour délivrer la quantité demandée';
      END IF;

      INSERT INTO public.stock_movements(
        company_id,product_id,warehouse_id,movement_type,quantity,
        reference_type,reference_id,note,created_by
      )
      VALUES(
        p_company_id,v_item.product_id,v_wh,'adjustment_out',v_qty,
        'spare_part_request',p_request_id,'Sortie demande '||v_req.request_number,auth.uid()
      );

      UPDATE public.spare_part_request_items
      SET issued_quantity=issued_quantity+v_qty,warehouse_id=v_wh
      WHERE id=v_item.id;
    END LOOP;

    SELECT bool_and(issued_quantity>=approved_quantity)
    INTO v_total
    FROM public.spare_part_request_items
    WHERE request_id=p_request_id AND company_id=p_company_id;

    UPDATE public.spare_part_requests
    SET status=CASE WHEN COALESCE(v_total,false) THEN 'fulfilled' ELSE 'partially_issued' END,
        issued_by=auth.uid(),
        issued_at=now(),
        completed_at=CASE WHEN COALESCE(v_total,false) THEN now() ELSE NULL END,
        updated_at=now()
    WHERE id=p_request_id AND company_id=p_company_id;
  END IF;

  IF p_action='approve' THEN
    v_notice_type := 'spare_part_request_approved';
    v_notice_title := 'Bon de sortie accepté';
    v_notice_message := 'Votre demande '||v_req.request_number||
      ' a été acceptée par '||v_actor_name||
      '. Elle est en attente de préparation par le magasinier.';
  ELSIF p_action='reject' THEN
    v_notice_type := 'spare_part_request_rejected';
    v_notice_title := 'Demande de sortie refusée';
    v_notice_message := 'Votre demande '||v_req.request_number||
      ' a été refusée par '||v_actor_name||
      '. Motif : '||COALESCE(NULLIF(BTRIM(p_rejection_reason),''),'Non précisé');
  ELSIF COALESCE(v_total,false) THEN
    v_notice_type := 'spare_part_request_fulfilled';
    v_notice_title := 'Pièces délivrées — demande clôturée';
    v_notice_message := 'Votre demande '||v_req.request_number||
      ' a été entièrement délivrée par le magasinier '||v_actor_name||'.';
  ELSE
    v_notice_type := 'spare_part_request_partially_issued';
    v_notice_title := 'Délivrance partielle de pièces';
    v_notice_message := 'Une partie des pièces de votre demande '||v_req.request_number||
      ' a été délivrée par le magasinier '||v_actor_name||'.';
  END IF;

  INSERT INTO public.notifications(
    company_id,recipient_user_id,actor_user_id,notification_type,
    title,message,entity_type,entity_id
  )
  VALUES(
    p_company_id,v_req.requested_by,auth.uid(),v_notice_type,
    v_notice_title,v_notice_message,'spare_part_request',p_request_id
  );

  RETURN p_request_id;
END
$function$

