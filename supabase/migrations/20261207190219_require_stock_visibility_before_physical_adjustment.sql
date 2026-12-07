-- Prevent stock quantity probing through the physical-stock adjustment RPC.
-- A caller must have read access to both the warehouse and product before
-- the function reads current stock or returns a no-op result.
CREATE OR REPLACE FUNCTION public.set_spare_part_physical_stock(
  p_company_id uuid,
  p_product_id uuid,
  p_warehouse_id uuid,
  p_location_id uuid,
  p_quantity numeric,
  p_note text DEFAULT NULL::text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_current numeric := 0;
  v_difference numeric := 0;
  v_cost numeric := 0;
  v_movement_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentification requise' USING errcode = '42501';
  END IF;
  IF NOT private.has_company_access(p_company_id) THEN
    RAISE EXCEPTION 'Adhésion active à la société requise' USING errcode = '42501';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 0 THEN
    RAISE EXCEPTION 'La quantité physique doit être supérieure ou égale à zéro';
  END IF;

  -- Check visibility before reading the product cost or current warehouse balance.
  IF NOT private.has_module_permission(p_company_id, ARRAY['stock','inventory','transfers','spareParts','requests'], 'view')
     OR NOT private.can_access_warehouse(p_company_id, p_warehouse_id, 'view')
     OR NOT private.can_access_product(p_company_id, p_product_id, 'view') THEN
    RAISE EXCEPTION 'Droit de consultation requis sur le magasin et la pièce' USING errcode = '42501';
  END IF;

  SELECT COALESCE(purchase_price, 0)
    INTO v_cost
  FROM public.products
  WHERE id = p_product_id AND company_id = p_company_id AND is_active
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pièce introuvable ou inactive';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.warehouses
    WHERE id = p_warehouse_id AND company_id = p_company_id AND is_active
  ) THEN
    RAISE EXCEPTION 'Magasin invalide';
  END IF;

  IF p_location_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.storage_locations
    WHERE id = p_location_id AND company_id = p_company_id
      AND warehouse_id = p_warehouse_id AND is_active
  ) THEN
    RAISE EXCEPTION 'Emplacement invalide pour ce magasin';
  END IF;

  SELECT COALESCE(SUM(
    CASE
      WHEN movement_type IN ('opening','purchase','return_in','transfer_in','adjustment_in') THEN quantity
      WHEN movement_type IN ('sale','return_out','transfer_out','adjustment_out') THEN -quantity
      ELSE 0
    END
  ), 0)
  INTO v_current
  FROM public.stock_movements
  WHERE company_id = p_company_id
    AND product_id = p_product_id
    AND warehouse_id = p_warehouse_id;

  v_difference := p_quantity - v_current;
  IF v_difference = 0 THEN
    RETURN NULL;
  END IF;

  IF v_difference > 0 THEN
    IF NOT private.has_module_permission(p_company_id, ARRAY['stock','inventory','transfers'], 'receive')
       OR NOT private.can_access_warehouse(p_company_id, p_warehouse_id, 'receive')
       OR NOT private.can_access_product(p_company_id, p_product_id, 'receive') THEN
      RAISE EXCEPTION 'Droit de réception requis sur le magasin et la pièce' USING errcode = '42501';
    END IF;

    INSERT INTO public.stock_movements(
      company_id, product_id, warehouse_id, location_id, movement_type,
      quantity, unit_cost, reference_type, note, created_by
    ) VALUES (
      p_company_id, p_product_id, p_warehouse_id, p_location_id, 'adjustment_in',
      v_difference, v_cost, 'spare_part_physical_stock',
      COALESCE(NULLIF(btrim(p_note), ''), 'Ajustement de la quantité physique depuis la fiche pièce'),
      auth.uid()
    ) RETURNING id INTO v_movement_id;
  ELSE
    IF NOT private.has_module_permission(p_company_id, ARRAY['stock','requests','spareParts'], 'issue')
       OR NOT private.can_access_warehouse(p_company_id, p_warehouse_id, 'issue')
       OR NOT private.can_access_product(p_company_id, p_product_id, 'issue') THEN
      RAISE EXCEPTION 'Droit de sortie requis sur le magasin et la pièce' USING errcode = '42501';
    END IF;

    INSERT INTO public.stock_movements(
      company_id, product_id, warehouse_id, location_id, movement_type,
      quantity, unit_cost, reference_type, note, created_by
    ) VALUES (
      p_company_id, p_product_id, p_warehouse_id, p_location_id, 'adjustment_out',
      abs(v_difference), v_cost, 'spare_part_physical_stock',
      COALESCE(NULLIF(btrim(p_note), ''), 'Ajustement de la quantité physique depuis la fiche pièce'),
      auth.uid()
    ) RETURNING id INTO v_movement_id;
  END IF;

  RETURN v_movement_id;
END;
$function$;
