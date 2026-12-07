
-- Global SOPs and unlinked part references are company-wide master data.
-- Unit-scoped users may maintain only records tied to their own unit/product/equipment.
DROP POLICY IF EXISTS engineering_part_refs_insert_scoped ON public.engineering_part_refs;
CREATE POLICY engineering_part_refs_insert_scoped ON public.engineering_part_refs
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engParts'],'create')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'create'))
    OR (product_id IS NULL AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
);

DROP POLICY IF EXISTS engineering_part_refs_update_scoped ON public.engineering_part_refs;
CREATE POLICY engineering_part_refs_update_scoped ON public.engineering_part_refs
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts'],'edit')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'edit'))
    OR (product_id IS NULL AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engParts'],'edit')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'edit'))
    OR (product_id IS NULL AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
);

DROP POLICY IF EXISTS engineering_part_refs_delete_scoped ON public.engineering_part_refs;
CREATE POLICY engineering_part_refs_delete_scoped ON public.engineering_part_refs
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engParts'],'delete')
  AND (
    (product_id IS NOT NULL AND private.can_access_product(company_id,product_id,'delete'))
    OR (product_id IS NULL AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
);

DROP POLICY IF EXISTS sop_insert_scoped ON public.sop;
CREATE POLICY sop_insert_scoped ON public.sop
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engSop'],'create')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'create')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'create')))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'create'))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
);

DROP POLICY IF EXISTS sop_update_scoped ON public.sop;
CREATE POLICY sop_update_scoped ON public.sop
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop'],'edit')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'edit')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'edit')))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'edit'))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engSop'],'edit')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'edit')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'edit')))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'edit'))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
);

DROP POLICY IF EXISTS sop_delete_scoped ON public.sop;
CREATE POLICY sop_delete_scoped ON public.sop
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop'],'delete')
  AND (
    (NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'delete')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'delete')))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'delete'))
    OR (NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_company_access(company_id,ARRAY['owner','admin','director']))
  )
);
NOTIFY pgrst,'reload schema';

