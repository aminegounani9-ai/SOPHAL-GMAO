-- Tighten product-level authorization before inventory adjustments and stock issues.
-- No existing inventory data is changed by applying this function-definition migration.

CREATE OR REPLACE FUNCTION public.approve_inventory_count(p_company_id uuid, p_count_id uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v_count record; v_item record; v_expected numeric; v_diff numeric;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Seul un responsable peut valider le rapprochement d’inventaire' USING errcode='42501'; END IF;
  IF NOT private.has_company_access(p_company_id) THEN RAISE EXCEPTION 'Adhésion active à la société requise' USING errcode='42501'; END IF;
  IF NOT private.has_module_permission(p_company_id,ARRAY['inventory'],'approve') THEN RAISE EXCEPTION 'Droit de validation du module Inventaire requis' USING errcode='42501'; END IF;
  SELECT * INTO v_count FROM public.inventory_counts WHERE id=p_count_id AND company_id=p_company_id FOR UPDATE;
  IF NOT FOUND OR v_count.status<>'draft' THEN RAISE EXCEPTION 'Inventaire introuvable ou déjà validé'; END IF;
  IF NOT private.can_access_warehouse(p_company_id,v_count.warehouse_id,'approve') THEN RAISE EXCEPTION 'Droit de validation requis sur cet entrepôt' USING errcode='42501'; END IF;
  FOR v_item IN SELECT * FROM public.inventory_count_items WHERE count_id=p_count_id AND company_id=p_company_id FOR UPDATE LOOP
    PERFORM 1 FROM public.products WHERE id=v_item.product_id AND company_id=p_company_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Pièce invalide dans le comptage: %',v_item.product_id; END IF;
    IF NOT private.can_access_product(p_company_id,v_item.product_id,'inventory') THEN
      RAISE EXCEPTION 'Droit d’inventaire insuffisant sur une pièce du comptage' USING errcode='42501';
    END IF;
    SELECT COALESCE(SUM(CASE
      WHEN movement_type IN ('opening','purchase','return_in','transfer_in','adjustment_in') THEN quantity
      WHEN movement_type IN ('sale','return_out','transfer_out','adjustment_out') THEN -quantity ELSE 0 END),0)
    INTO v_expected FROM public.stock_movements
    WHERE company_id=p_company_id AND product_id=v_item.product_id AND warehouse_id=v_count.warehouse_id;
    v_diff:=v_item.counted_quantity-v_expected;
    UPDATE public.inventory_count_items SET expected_quantity=v_expected,difference=v_diff WHERE id=v_item.id AND company_id=p_company_id;
    IF v_diff>0 THEN
      INSERT INTO public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
      VALUES(p_company_id,v_item.product_id,v_count.warehouse_id,'adjustment_in',v_diff,'inventory_count',p_count_id,'Écart inventaire '||v_count.count_number,auth.uid());
    ELSIF v_diff<0 THEN
      INSERT INTO public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
      VALUES(p_company_id,v_item.product_id,v_count.warehouse_id,'adjustment_out',abs(v_diff),'inventory_count',p_count_id,'Écart inventaire '||v_count.count_number,auth.uid());
    END IF;
  END LOOP;
  UPDATE public.inventory_counts SET status='posted' WHERE id=p_count_id AND company_id=p_company_id;
  RETURN p_count_id;
END
$function$;

CREATE OR REPLACE FUNCTION public.process_spare_part_request(
  p_company_id uuid,p_request_id uuid,p_action text,
  p_rejection_reason text DEFAULT NULL::text,p_issue_lines jsonb DEFAULT '[]'::jsonb
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v_req public.spare_part_requests%ROWTYPE; v_item record; v_line jsonb; v_qty numeric; v_total boolean; v_wh uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT private.has_company_access(p_company_id) THEN RAISE EXCEPTION 'Accès refusé' USING errcode='42501'; END IF;
  SELECT * INTO v_req FROM public.spare_part_requests WHERE id=p_request_id AND company_id=p_company_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Demande introuvable'; END IF;
  IF p_action IN ('approve','reject') THEN
    IF NOT private.can_access_spare_request(p_company_id,p_request_id,'approve') THEN RAISE EXCEPTION 'Approbation refusée : module ou affectation insuffisants' USING errcode='42501'; END IF;
  ELSIF p_action='issue' THEN
    IF NOT private.can_access_spare_request(p_company_id,p_request_id,'issue') THEN RAISE EXCEPTION 'Droit de délivrance requis' USING errcode='42501'; END IF;
  ELSE RAISE EXCEPTION 'Action inconnue'; END IF;

  IF p_action='approve' THEN
    IF v_req.status<>'submitted' THEN RAISE EXCEPTION 'La demande ne peut plus être approuvée'; END IF;
    UPDATE public.spare_part_request_items SET approved_quantity=requested_quantity WHERE request_id=p_request_id AND company_id=p_company_id;
    UPDATE public.spare_part_requests SET status='approved',reviewer_id=auth.uid(),reviewed_at=now(),updated_at=now() WHERE id=p_request_id AND company_id=p_company_id;
  ELSIF p_action='reject' THEN
    IF v_req.status<>'submitted' THEN RAISE EXCEPTION 'La demande ne peut plus être rejetée'; END IF;
    IF NULLIF(btrim(p_rejection_reason),'') IS NULL THEN RAISE EXCEPTION 'Motif de refus obligatoire'; END IF;
    UPDATE public.spare_part_requests SET status='rejected',reviewer_id=auth.uid(),reviewed_at=now(),rejection_reason=p_rejection_reason,updated_at=now() WHERE id=p_request_id AND company_id=p_company_id;
  ELSIF p_action='issue' THEN
    IF v_req.status NOT IN ('approved','partially_issued') OR jsonb_typeof(p_issue_lines)<>'array' OR jsonb_array_length(p_issue_lines)=0 THEN
      RAISE EXCEPTION 'La demande doit être approuvée avant délivrance';
    END IF;
    FOR v_line IN SELECT value FROM jsonb_array_elements(p_issue_lines) LOOP
      SELECT * INTO v_item FROM public.spare_part_request_items
      WHERE id=(v_line->>'item_id')::uuid AND request_id=p_request_id AND company_id=p_company_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ligne introuvable'; END IF;
      v_qty:=(v_line->>'quantity')::numeric;
      v_wh:=COALESCE(NULLIF(v_line->>'warehouse_id','')::uuid,v_item.warehouse_id);
      IF v_qty<=0 OR v_item.issued_quantity+v_qty>v_item.approved_quantity THEN RAISE EXCEPTION 'Quantité délivrée invalide pour la ligne'; END IF;
      IF v_wh IS NULL OR NOT EXISTS(SELECT 1 FROM public.warehouses w WHERE w.id=v_wh AND w.company_id=p_company_id AND w.is_active) THEN RAISE EXCEPTION 'Sélectionnez un entrepôt valide pour chaque pièce'; END IF;
      IF NOT private.can_access_warehouse(p_company_id,v_wh,'issue') THEN RAISE EXCEPTION 'Vous ne disposez pas du droit de sortie sur cet entrepôt' USING errcode='42501'; END IF;
      IF NOT private.can_access_product(p_company_id,v_item.product_id,'issue') THEN RAISE EXCEPTION 'Droit de sortie insuffisant sur cette pièce ou affectation hors périmètre' USING errcode='42501'; END IF;
      PERFORM 1 FROM public.products WHERE id=v_item.product_id AND company_id=p_company_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Pièce introuvable'; END IF;
      IF (SELECT COALESCE(SUM(CASE
        WHEN movement_type IN ('opening','purchase','return_in','transfer_in','adjustment_in') THEN quantity
        WHEN movement_type IN ('sale','return_out','transfer_out','adjustment_out') THEN -quantity ELSE 0 END),0)
        FROM public.stock_movements WHERE company_id=p_company_id AND product_id=v_item.product_id AND warehouse_id=v_wh)<v_qty THEN
        RAISE EXCEPTION 'Stock insuffisant pour délivrer la quantité demandée';
      END IF;
      INSERT INTO public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
      VALUES(p_company_id,v_item.product_id,v_wh,'adjustment_out',v_qty,'spare_part_request',p_request_id,'Sortie demande '||v_req.request_number,auth.uid());
      UPDATE public.spare_part_request_items SET issued_quantity=issued_quantity+v_qty,warehouse_id=v_wh WHERE id=v_item.id;
    END LOOP;
    SELECT bool_and(issued_quantity>=approved_quantity) INTO v_total FROM public.spare_part_request_items WHERE request_id=p_request_id AND company_id=p_company_id;
    UPDATE public.spare_part_requests SET status=CASE WHEN COALESCE(v_total,false) THEN 'fulfilled' ELSE 'partially_issued' END,
      issued_by=auth.uid(),issued_at=now(),completed_at=CASE WHEN COALESCE(v_total,false) THEN now() ELSE NULL END,updated_at=now()
    WHERE id=p_request_id AND company_id=p_company_id;
  END IF;

  INSERT INTO public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
  VALUES(p_company_id,v_req.requested_by,auth.uid(),'spare_part_request_update','Mise à jour de la demande de sortie',
    'La demande '||v_req.request_number||' a été '||CASE WHEN p_action='approve' THEN 'approuvée' WHEN p_action='reject' THEN 'refusée' ELSE 'délivrée par le magasinier' END||'.',
    'spare_part_request',p_request_id);
  RETURN p_request_id;
END
$function$;

CREATE OR REPLACE FUNCTION public.update_spare_part_reservation(p_company_id uuid,p_reservation_id uuid,p_action text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v record; v_on_hand numeric;
BEGIN
  IF auth.uid() IS NULL OR NOT private.has_company_access(p_company_id) THEN RAISE EXCEPTION 'Accès refusé' USING errcode='42501'; END IF;
  IF p_action NOT IN ('issue','cancel') THEN RAISE EXCEPTION 'Action invalide'; END IF;
  SELECT * INTO v FROM public.spare_part_reservations WHERE id=p_reservation_id AND company_id=p_company_id FOR UPDATE;
  IF NOT FOUND OR v.status<>'reserved' THEN RAISE EXCEPTION 'Réservation introuvable ou déjà traitée'; END IF;
  IF NOT private.has_module_permission(p_company_id,ARRAY['spareParts','requests'],'issue')
     OR NOT private.can_access_warehouse(p_company_id,v.warehouse_id,'issue')
     OR NOT private.can_access_product(p_company_id,v.product_id,'issue') THEN
    RAISE EXCEPTION 'Droit de délivrance requis sur cet entrepôt et cet article' USING errcode='42501';
  END IF;
  IF p_action='issue' THEN
    PERFORM 1 FROM public.products WHERE id=v.product_id AND company_id=p_company_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Pièce introuvable'; END IF;
    SELECT COALESCE(SUM(CASE
      WHEN movement_type IN ('opening','purchase','return_in','transfer_in','adjustment_in') THEN quantity
      WHEN movement_type IN ('sale','return_out','transfer_out','adjustment_out') THEN -quantity ELSE 0 END),0)
    INTO v_on_hand FROM public.stock_movements
    WHERE company_id=p_company_id AND product_id=v.product_id AND warehouse_id=v.warehouse_id;
    IF v.quantity>v_on_hand THEN RAISE EXCEPTION 'Stock physique insuffisant pour délivrer cette réservation'; END IF;
    INSERT INTO public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
    VALUES(p_company_id,v.product_id,v.warehouse_id,'adjustment_out',v.quantity,'spare_part_reservation',v.id,
      'Sortie réservation '||v.reservation_number||CASE WHEN v.work_order_reference IS NOT NULL THEN ' · OT '||v.work_order_reference ELSE '' END,auth.uid());
    UPDATE public.spare_part_reservations SET status='issued',updated_at=now() WHERE id=v.id AND company_id=p_company_id AND status='reserved';
  ELSE
    UPDATE public.spare_part_reservations SET status='cancelled',updated_at=now() WHERE id=v.id AND company_id=p_company_id AND status='reserved';
  END IF;
  RETURN v.id;
END
$function$;
