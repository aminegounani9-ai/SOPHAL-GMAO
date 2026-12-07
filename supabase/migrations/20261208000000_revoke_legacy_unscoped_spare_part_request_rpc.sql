-- Retire the legacy request RPC that does not populate canonical Site/Service/Unit/Equipment scope.
-- Current unified UI uses create_spare_part_issue_request or
-- create_engineering_linked_spare_part_request, both of which validate canonical scope.
-- Keep the function and historical data intact; only remove client EXECUTE access.
REVOKE EXECUTE ON FUNCTION public.create_spare_part_request(
  uuid, text, jsonb, text, text, text, text, text, date, text
) FROM authenticated;
