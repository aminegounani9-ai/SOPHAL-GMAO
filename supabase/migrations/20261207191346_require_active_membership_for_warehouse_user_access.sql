CREATE OR REPLACE FUNCTION private.validate_warehouse_user_access()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.company_members cm
    WHERE cm.company_id = NEW.company_id
      AND cm.user_id = NEW.user_id
      AND cm.is_active
  ) THEN
    RAISE EXCEPTION 'L’utilisateur doit être membre actif de cette entreprise.'
      USING errcode = '23514';
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.validate_warehouse_user_access() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS validate_warehouse_user_access_before_write ON public.warehouse_user_access;

CREATE TRIGGER validate_warehouse_user_access_before_write
BEFORE INSERT OR UPDATE OF company_id, user_id
ON public.warehouse_user_access
FOR EACH ROW
EXECUTE FUNCTION private.validate_warehouse_user_access();
