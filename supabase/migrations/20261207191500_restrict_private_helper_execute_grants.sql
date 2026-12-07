-- Restrict helper execution to authenticated callers and keep trigger-only functions non-callable.
REVOKE EXECUTE ON FUNCTION private.can_access_engineering_unit_label(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.can_access_engineering_unit_label(uuid, text, text) TO authenticated;
REVOKE ALL ON FUNCTION private.enforce_nonnegative_stock_movement() FROM PUBLIC, anon, authenticated;
