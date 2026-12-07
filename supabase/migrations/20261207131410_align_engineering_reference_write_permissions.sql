
-- Complete the module-permission contract for Engineering technical references and SOPs.
DROP POLICY IF EXISTS engineering_part_refs_insert_management ON public.engineering_part_refs;
CREATE POLICY engineering_part_refs_insert_scoped ON public.engineering_part_refs
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engParts'],'create')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'create'))
    OR (product_id IS NULL AND private.has_any_scope_permission(company_id,'create'))
  )
);

DROP POLICY IF EXISTS engineering_part_refs_update_management ON public.engineering_part_refs;
CREATE POLICY engineering_part_refs_update_scoped ON public.engineering_part_refs
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts'],'edit')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'edit'))
    OR (product_id IS NULL AND private.has_any_scope_permission(company_id,'edit'))
  )
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engParts'],'edit')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'edit'))
    OR (product_id IS NULL AND private.has_any_scope_permission(company_id,'edit'))
  )
);

DROP POLICY IF EXISTS engineering_part_refs_delete_admin ON public.engineering_part_refs;
CREATE POLICY engineering_part_refs_delete_scoped ON public.engineering_part_refs
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts'],'delete')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'delete'))
    OR (product_id IS NULL AND private.has_any_scope_permission(company_id,'delete'))
  )
);

DROP POLICY IF EXISTS sop_insert_management ON public.sop;
CREATE POLICY sop_insert_scoped ON public.sop
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engSop'],'create')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL AND private.can_access_equipment_tag(company_id,machine,'create'))
    OR (
      NULLIF(BTRIM(unite),'') IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM public.org_units u
        LEFT JOIN public.org_sites st ON st.company_id=u.company_id AND st.id=u.site_id
        WHERE u.company_id=sop.company_id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
          )
          AND private.has_scope_assignment(u.company_id,'create',st.management_id,u.site_id,u.service_id,u.department_id,u.id,NULL,NULL)
      )
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'create')
    )
  )
);

DROP POLICY IF EXISTS sop_update_management ON public.sop;
CREATE POLICY sop_update_scoped ON public.sop
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop'],'edit')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL AND private.can_access_equipment_tag(company_id,machine,'edit'))
    OR (
      NULLIF(BTRIM(unite),'') IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM public.org_units u
        LEFT JOIN public.org_sites st ON st.company_id=u.company_id AND st.id=u.site_id
        WHERE u.company_id=sop.company_id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
          )
          AND private.has_scope_assignment(u.company_id,'edit',st.management_id,u.site_id,u.service_id,u.department_id,u.id,NULL,NULL)
      )
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'edit')
    )
  )
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engSop'],'edit')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL AND private.can_access_equipment_tag(company_id,machine,'edit'))
    OR (
      NULLIF(BTRIM(unite),'') IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM public.org_units u
        LEFT JOIN public.org_sites st ON st.company_id=u.company_id AND st.id=u.site_id
        WHERE u.company_id=sop.company_id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
          )
          AND private.has_scope_assignment(u.company_id,'edit',st.management_id,u.site_id,u.service_id,u.department_id,u.id,NULL,NULL)
      )
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'edit')
    )
  )
);

DROP POLICY IF EXISTS sop_delete_admin ON public.sop;
CREATE POLICY sop_delete_scoped ON public.sop
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop'],'delete')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL AND private.can_access_equipment_tag(company_id,machine,'delete'))
    OR (
      NULLIF(BTRIM(unite),'') IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM public.org_units u
        LEFT JOIN public.org_sites st ON st.company_id=u.company_id AND st.id=u.site_id
        WHERE u.company_id=sop.company_id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(sop.unite,'[^A-Z0-9]','','g'))
          )
          AND private.has_scope_assignment(u.company_id,'delete',st.management_id,u.site_id,u.service_id,u.department_id,u.id,NULL,NULL)
      )
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'delete')
    )
  )
);
NOTIFY pgrst,'reload schema';

