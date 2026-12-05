CREATE OR REPLACE FUNCTION public.create_engineering_spare_part_request(
 p_company_id uuid,
 p_panne_id bigint,
 p_request_number text,
 p_lines jsonb,
 p_requested_for text,
 p_department text,
 p_work_order_reference text,
 p_equipment_tag text,
 p_priority text,
 p_required_date date,
 p_justification text,
 p_site_id uuid,
 p_unit_id uuid,
 p_service_id uuid,
 p_department_id uuid,
 p_equipment_id uuid,
 p_requested_for_user_id uuid
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO ''
AS $function$
begin
 return public.create_engineering_linked_spare_part_request(
  p_panne_id => p_panne_id,
  p_company_id => p_company_id,
  p_request_number => p_request_number,
  p_lines => p_lines,
  p_requested_for => p_requested_for,
  p_department => p_department,
  p_priority => p_priority,
  p_required_date => p_required_date,
  p_justification => p_justification,
  p_site_id => p_site_id,
  p_unit_id => p_unit_id,
  p_service_id => p_service_id,
  p_department_id => p_department_id,
  p_equipment_id => p_equipment_id,
  p_requested_for_user_id => p_requested_for_user_id
 );
end;
$function$;
