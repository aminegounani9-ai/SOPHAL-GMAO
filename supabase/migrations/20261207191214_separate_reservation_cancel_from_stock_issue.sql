CREATE OR REPLACE FUNCTION public.update_spare_part_reservation(
  p_company_id uuid,
  p_reservation_id uuid,
  p_action text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v record;
  v_on_hand numeric;
BEGIN
  IF auth.uid() IS NULL OR NOT private.has_company_access(p_company_id) THEN
    RAISE EXCEPTION 'Accès refusé' USING errcode='42501';
  END IF;
  IF p_action NOT IN ('issue','cancel') THEN
    RAISE EXCEPTION 'Action invalide';
  END IF;

  SELECT * INTO v
  FROM public.spare_part_reservations
  WHERE id=p_reservation_id AND company_id=p_company_id
  FOR UPDATE;

  IF NOT FOUND OR v.status<>'reserved' THEN
    RAISE EXCEPTION 'Réservation introuvable ou déjà traitée';
  END IF;

  IF p_action='issue' THEN
    IF NOT private.has_module_permission(p_company_id,ARRAY['spareParts','requests'],'issue')
       OR NOT private.can_access_warehouse(p_company_id,v.warehouse_id,'issue')
       OR NOT private.can_access_product(p_company_id,v.product_id,'issue') THEN
      RAISE EXCEPTION 'Droit de délivrance requis sur cet entrepôt et cet article' USING errcode='42501';
    END IF;

    PERFORM 1 FROM public.products
    WHERE id=v.product_id AND company_id=p_company_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Pièce introuvable'; END IF;

    SELECT COALESCE(SUM(CASE
      WHEN movement_type IN ('opening','purchase','return_in','transfer_in','adjustment_in') THEN quantity
      WHEN movement_type IN ('sale','return_out','transfer_out','adjustment_out') THEN -quantity
      ELSE 0 END),0)
    INTO v_on_hand
    FROM public.stock_movements
    WHERE company_id=p_company_id AND product_id=v.product_id AND warehouse_id=v.warehouse_id;

    IF v.quantity>v_on_hand THEN
      RAISE EXCEPTION 'Stock physique insuffisant pour délivrer cette réservation';
    END IF;

    INSERT INTO public.stock_movements(
      company_id,product_id,warehouse_id,movement_type,quantity,
      reference_type,reference_id,note,created_by
    ) VALUES (
      p_company_id,v.product_id,v.warehouse_id,'adjustment_out',v.quantity,
      'spare_part_reservation',v.id,
      'Sortie réservation '||v.reservation_number||
        CASE WHEN v.work_order_reference IS NOT NULL THEN ' · OT '||v.work_order_reference ELSE '' END,
      auth.uid()
    );

    UPDATE public.spare_part_reservations
    SET status='issued',updated_at=now()
    WHERE id=v.id AND company_id=p_company_id AND status='reserved';
  ELSE
    -- Cancellation is not a stock issue. The reservation creator may cancel
    -- their own reservation; supervisors/admins need module edit permission.
    IF NOT private.can_access_warehouse(p_company_id,v.warehouse_id,'view')
       OR NOT private.can_access_product(p_company_id,v.product_id,'view')
       OR NOT (
         v.created_by=auth.uid()
         OR private.has_module_permission(p_company_id,ARRAY['spareParts','requests'],'edit')
       ) THEN
      RAISE EXCEPTION 'Droit d''annulation requis sur cette réservation' USING errcode='42501';
    END IF;

    UPDATE public.spare_part_reservations
    SET status='cancelled',updated_at=now()
    WHERE id=v.id AND company_id=p_company_id AND status='reserved';
  END IF;

  RETURN v.id;
END
$function$;
