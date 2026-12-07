
CREATE OR REPLACE FUNCTION public.list_engineering_assigned_staff(p_company_id uuid)
RETURNS TABLE(
  id uuid, matricule text, nom text, prenom text, fonction text,
  service text, role text, actif boolean, toutes_unites boolean, units text[]
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.company_members cm
    WHERE cm.company_id=p_company_id AND cm.user_id=auth.uid() AND cm.is_active
  ) THEN
    RAISE EXCEPTION 'Accès refusé' USING errcode='42501';
  END IF;

  IF NOT private.has_module_permission(
    p_company_id,
    ARRAY['engDashboard','engBreakdowns','engBreakdownList','engStats','engPm','engOperating','engParts','engRequests','engSop','engSettings'],
    'view'
  ) THEN
    RAISE EXCEPTION 'Permission Engineering requise' USING errcode='42501';
  END IF;

  IF NOT private.has_any_scope_permission(p_company_id,'view') THEN
    RAISE EXCEPTION 'Aucune unité ou périmètre actif affecté' USING errcode='42501';
  END IF;

  RETURN QUERY
  SELECT
    e.id,e.matricule,e.nom,e.prenom,e.fonction,e.service,e.role,e.actif,e.toutes_unites,
    COALESCE((
      SELECT array_agg(DISTINCT eu.unite ORDER BY eu.unite)
      FROM public.effectif_unites eu
      WHERE eu.company_id=e.company_id AND eu.effectif_id=e.id
        AND EXISTS (
          SELECT 1 FROM public.org_units u
          WHERE u.company_id=eu.company_id
            AND (
              upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
              OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
            )
            AND private.can_view_org_unit(u.company_id,u.id)
        )
    ),ARRAY[]::text[]) AS units
  FROM public.effectif e
  WHERE e.company_id=p_company_id AND e.actif IS TRUE
    AND (
      e.toutes_unites IS TRUE
      OR EXISTS (
        SELECT 1 FROM public.effectif_unites eu
        JOIN public.org_units u ON u.company_id=eu.company_id
        WHERE eu.company_id=e.company_id AND eu.effectif_id=e.id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
          )
          AND private.can_view_org_unit(u.company_id,u.id)
      )
    )
  ORDER BY e.nom,e.prenom;
END;
$function$;

REVOKE ALL ON FUNCTION public.list_engineering_assigned_staff(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_engineering_assigned_staff(uuid) TO authenticated;
NOTIFY pgrst,'reload schema';

