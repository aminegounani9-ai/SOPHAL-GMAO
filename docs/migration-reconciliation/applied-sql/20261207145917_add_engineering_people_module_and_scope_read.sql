ALTER TABLE public.user_module_permissions
  DROP CONSTRAINT IF EXISTS user_module_permissions_module_key_check;
ALTER TABLE public.user_module_permissions
  ADD CONSTRAINT user_module_permissions_module_key_check
  CHECK (module_key = ANY (ARRAY[
    'dashboard','spareParts','equipment','requests','stock','warehouses','locations',
    'transfers','inventory','reports','organization','users','settings','products',
    'categories','customers','purchases','sales','returns','expenses','payments',
    'projects','engDashboard','engSettings','engBreakdowns','engBreakdownList',
    'engStats','engPm','engOperating','engParts','engRequests','engSop','engPeople'
  ]::text[]));

ALTER POLICY org_equipment_member_read ON public.org_equipment
  USING (
    private.has_module_permission(company_id, ARRAY[
      'equipment','spareParts','requests','projects','warehouses','stock','inventory',
      'transfers','locations','lots','reports','engDashboard','engBreakdowns',
      'engBreakdownList','engStats','engPm','engOperating','engParts','engRequests',
      'engSop','engSettings','engPeople'
    ], 'view')
    AND private.can_view_org_equipment(company_id, id)
  );

ALTER POLICY org_sites_member_read ON public.org_sites
  USING (
    private.has_module_permission(company_id, ARRAY[
      'organization','equipment','spareParts','requests','projects','stock','warehouses',
      'inventory','transfers','locations','engPeople'
    ], 'view')
    AND private.can_view_org_site(company_id, id)
  );

ALTER POLICY org_services_member_read ON public.org_services
  USING (
    private.has_module_permission(company_id, ARRAY[
      'organization','equipment','spareParts','requests','projects','stock','warehouses',
      'inventory','transfers','locations','engPeople'
    ], 'view')
    AND private.can_view_org_service(company_id, id)
  );

ALTER POLICY org_units_member_read ON public.org_units
  USING (
    private.has_module_permission(company_id, ARRAY[
      'organization','equipment','spareParts','requests','projects','stock','warehouses',
      'inventory','transfers','locations','engPeople'
    ], 'view')
    AND private.can_view_org_unit(company_id, id)
  );

ALTER POLICY org_departments_member_read ON public.org_departments
  USING (
    private.has_module_permission(company_id, ARRAY[
      'organization','equipment','spareParts','requests','projects','stock','warehouses',
      'inventory','transfers','locations','engPeople'
    ], 'view')
    AND private.can_view_org_department(company_id, id)
  );

CREATE OR REPLACE FUNCTION public.list_engineering_assigned_staff(p_company_id uuid)
RETURNS TABLE(
  id uuid,
  matricule text,
  nom text,
  prenom text,
  fonction text,
  service text,
  role text,
  actif boolean,
  toutes_unites boolean,
  units text[]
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
    ARRAY['engPeople','engDashboard','engBreakdowns','engBreakdownList','engStats',
      'engPm','engOperating','engParts','engRequests','engSop','engSettings'],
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
        AND (
          EXISTS (
            SELECT 1 FROM public.org_units u
            WHERE u.company_id=eu.company_id
              AND (
                upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
              )
              AND private.can_view_org_unit(u.company_id,u.id)
          )
          OR EXISTS (
            SELECT 1 FROM public.org_services sv
            WHERE sv.company_id=eu.company_id
              AND (
                upper(regexp_replace(coalesce(sv.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                OR upper(regexp_replace(coalesce(sv.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
              )
              AND private.can_view_org_service(sv.company_id,sv.id)
          )
          OR EXISTS (
            SELECT 1 FROM public.org_sites st
            WHERE st.company_id=eu.company_id
              AND (
                upper(regexp_replace(coalesce(st.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                OR upper(regexp_replace(coalesce(st.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
              )
              AND private.can_view_org_site(st.company_id,st.id)
          )
          OR EXISTS (
            SELECT 1 FROM public.org_departments d
            WHERE d.company_id=eu.company_id
              AND (
                upper(regexp_replace(coalesce(d.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                OR upper(regexp_replace(coalesce(d.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
              )
              AND private.can_view_org_department(d.company_id,d.id)
          )
          OR EXISTS (
            SELECT 1 FROM public.org_managements m
            WHERE m.company_id=eu.company_id
              AND (
                upper(regexp_replace(coalesce(m.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                OR upper(regexp_replace(coalesce(m.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
              )
              AND private.has_user_permission(m.company_id,'management',m.id,'view')
          )
        )
    ),ARRAY[]::text[]) AS units
  FROM public.effectif e
  WHERE e.company_id=p_company_id AND e.actif IS TRUE
    AND (
      e.toutes_unites IS TRUE
      OR EXISTS (
        SELECT 1 FROM public.effectif_unites eu
        WHERE eu.company_id=e.company_id AND eu.effectif_id=e.id
          AND (
            EXISTS (
              SELECT 1 FROM public.org_units u
              WHERE u.company_id=eu.company_id
                AND (
                  upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                  OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                )
                AND private.can_view_org_unit(u.company_id,u.id)
            )
            OR EXISTS (
              SELECT 1 FROM public.org_services sv
              WHERE sv.company_id=eu.company_id
                AND (
                  upper(regexp_replace(coalesce(sv.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                  OR upper(regexp_replace(coalesce(sv.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                )
                AND private.can_view_org_service(sv.company_id,sv.id)
            )
            OR EXISTS (
              SELECT 1 FROM public.org_sites st
              WHERE st.company_id=eu.company_id
                AND (
                  upper(regexp_replace(coalesce(st.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                  OR upper(regexp_replace(coalesce(st.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                )
                AND private.can_view_org_site(st.company_id,st.id)
            )
            OR EXISTS (
              SELECT 1 FROM public.org_departments d
              WHERE d.company_id=eu.company_id
                AND (
                  upper(regexp_replace(coalesce(d.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                  OR upper(regexp_replace(coalesce(d.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                )
                AND private.can_view_org_department(d.company_id,d.id)
            )
            OR EXISTS (
              SELECT 1 FROM public.org_managements m
              WHERE m.company_id=eu.company_id
                AND (
                  upper(regexp_replace(coalesce(m.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                  OR upper(regexp_replace(coalesce(m.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(eu.unite,'[^A-Z0-9]','','g'))
                )
                AND private.has_user_permission(m.company_id,'management',m.id,'view')
            )
          )
      )
    )
  ORDER BY e.nom,e.prenom;
END;
$function$;
