
CREATE TABLE IF NOT EXISTS public.engineering_stock_work_order_links (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 company_id uuid NOT NULL REFERENCES public.companies(id),
 panne_id bigint NOT NULL REFERENCES public.pannes(id) ON DELETE CASCADE,
 spare_part_request_id uuid NOT NULL REFERENCES public.spare_part_requests(id) ON DELETE CASCADE,
 created_at timestamptz NOT NULL DEFAULT now(),
 created_by uuid,
 UNIQUE(company_id,panne_id,spare_part_request_id)
);
ALTER TABLE public.engineering_stock_work_order_links ENABLE ROW LEVEL SECURITY;
CREATE POLICY engineering_stock_work_order_links_select ON public.engineering_stock_work_order_links FOR SELECT TO authenticated USING (private.is_company_member(company_id));
CREATE POLICY engineering_stock_work_order_links_insert ON public.engineering_stock_work_order_links FOR INSERT TO authenticated WITH CHECK (private.is_company_member(company_id));
CREATE POLICY engineering_stock_work_order_links_delete ON public.engineering_stock_work_order_links FOR DELETE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));
GRANT SELECT,INSERT,DELETE ON public.engineering_stock_work_order_links TO authenticated;

CREATE OR REPLACE FUNCTION public.complete_engineering_pm(
 p_pm_id bigint, p_technicien text, p_date_debut text, p_date_fin text,
 p_downtime integer DEFAULT 0, p_commentaire text DEFAULT NULL
) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
DECLARE v_pm public.pm_programmees%ROWTYPE; v_id bigint;
BEGIN
 SELECT * INTO v_pm FROM public.pm_programmees WHERE id=p_pm_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'PM introuvable'; END IF;
 IF NOT private.is_company_member(v_pm.company_id) THEN RAISE EXCEPTION 'Accès refusé'; END IF;
 INSERT INTO public.pm_realisees(company_id,uuid,id_pm_prog,machine_tag,machine_designation,unite,date_prevue,date_debut,date_fin,downtime,technicien,ponctualite,commentaire,statut,date_creation,source)
 VALUES(v_pm.company_id,gen_random_uuid()::text,v_pm.id,v_pm.machine_tag,v_pm.machine_designation,v_pm.unite,v_pm.date_prevue,p_date_debut,p_date_fin,GREATEST(COALESCE(p_downtime,0),0),p_technicien,
 CASE WHEN p_date_fin::date <= (v_pm.date_prevue::date + v_pm.tolerance_jours) THEN 'À l''heure' ELSE 'En retard' END,
 p_commentaire,'Réalisée',to_char(now(),'YYYY-MM-DD HH24:MI:SS'),'sophal-gmao')
 RETURNING id INTO v_id;
 UPDATE public.pm_programmees SET statut='Réalisée',date_modification=to_char(now(),'YYYY-MM-DD HH24:MI:SS') WHERE id=p_pm_id;
 RETURN v_id;
END $$;
REVOKE ALL ON FUNCTION public.complete_engineering_pm(bigint,text,text,text,integer,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.complete_engineering_pm(bigint,text,text,text,integer,text) TO authenticated;
