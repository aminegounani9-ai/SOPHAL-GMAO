
DO $$
DECLARE r record;
BEGIN
 FOR r IN SELECT schemaname,tablename,policyname FROM pg_policies
 WHERE schemaname='public' AND tablename=ANY(ARRAY['effectif','effectif_unites','sop','engineering_part_refs','machine_pieces','pannes','pm_programmees','pm_realisees','operating_time','panne_pieces','engineering_stock_access','engineering_stock_work_order_links'])
 LOOP EXECUTE format('DROP POLICY %I ON %I.%I',r.policyname,r.schemaname,r.tablename); END LOOP;
END $$;

-- Employee directory: visible only to management and maintenance supervisors.
CREATE POLICY effectif_read_management ON public.effectif FOR SELECT TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));
CREATE POLICY effectif_insert_admin ON public.effectif FOR INSERT TO authenticated
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin']));
CREATE POLICY effectif_update_management ON public.effectif FOR UPDATE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']))
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));
CREATE POLICY effectif_delete_admin ON public.effectif FOR DELETE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin']));
CREATE POLICY effectif_unites_read_management ON public.effectif_unites FOR SELECT TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));
CREATE POLICY effectif_unites_write_management ON public.effectif_unites FOR ALL TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']))
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));

-- Maintenance execution.
CREATE POLICY pannes_read_member ON public.pannes FOR SELECT TO authenticated
 USING (private.is_company_member(company_id));
CREATE POLICY pannes_write_maintenance ON public.pannes FOR INSERT TO authenticated
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']));
CREATE POLICY pannes_update_maintenance ON public.pannes FOR UPDATE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']))
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']));
CREATE POLICY pannes_delete_manager ON public.pannes FOR DELETE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));

CREATE POLICY pm_programmees_read_member ON public.pm_programmees FOR SELECT TO authenticated
 USING (private.is_company_member(company_id));
CREATE POLICY pm_programmees_insert_planner ON public.pm_programmees FOR INSERT TO authenticated
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader']));
CREATE POLICY pm_programmees_update_planner ON public.pm_programmees FOR UPDATE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader']))
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader']));
CREATE POLICY pm_programmees_delete_manager ON public.pm_programmees FOR DELETE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));

CREATE POLICY pm_realisees_read_member ON public.pm_realisees FOR SELECT TO authenticated
 USING (private.is_company_member(company_id));
CREATE POLICY pm_realisees_insert_maintenance ON public.pm_realisees FOR INSERT TO authenticated
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']));
CREATE POLICY pm_realisees_update_maintenance ON public.pm_realisees FOR UPDATE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader']))
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader']));
CREATE POLICY pm_realisees_delete_manager ON public.pm_realisees FOR DELETE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));

CREATE POLICY operating_time_read_member ON public.operating_time FOR SELECT TO authenticated
 USING (private.is_company_member(company_id));
CREATE POLICY operating_time_insert_maintenance ON public.operating_time FOR INSERT TO authenticated
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']));
CREATE POLICY operating_time_update_maintenance ON public.operating_time FOR UPDATE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']))
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']));
CREATE POLICY operating_time_delete_manager ON public.operating_time FOR DELETE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));

-- SOP and part references are shared read-only to members; controlled maintenance writes.
CREATE POLICY sop_read_member ON public.sop FOR SELECT TO authenticated USING (private.is_company_member(company_id));
CREATE POLICY sop_insert_management ON public.sop FOR INSERT TO authenticated WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));
CREATE POLICY sop_update_management ON public.sop FOR UPDATE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor'])) WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));
CREATE POLICY sop_delete_admin ON public.sop FOR DELETE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin']));

CREATE POLICY engineering_part_refs_read_member ON public.engineering_part_refs FOR SELECT TO authenticated USING (private.is_company_member(company_id));
CREATE POLICY engineering_part_refs_insert_management ON public.engineering_part_refs FOR INSERT TO authenticated WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));
CREATE POLICY engineering_part_refs_update_management ON public.engineering_part_refs FOR UPDATE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor'])) WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor']));
CREATE POLICY engineering_part_refs_delete_admin ON public.engineering_part_refs FOR DELETE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin']));

CREATE POLICY machine_pieces_read_member ON public.machine_pieces FOR SELECT TO authenticated USING (private.is_company_member(company_id));
CREATE POLICY machine_pieces_write_maintenance ON public.machine_pieces FOR INSERT TO authenticated WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','manager','supervisor','shift_leader','technician']));
CREATE POLICY machine_pieces_update_maintenance ON public.machine_pieces FOR UPDATE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin','manager','supervisor','shift_leader','technician'])) WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','manager','supervisor','shift_leader','technician']));
CREATE POLICY machine_pieces_delete_manager ON public.machine_pieces FOR DELETE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));

CREATE POLICY panne_pieces_read_member ON public.panne_pieces FOR SELECT TO authenticated USING (private.is_company_member(company_id));
CREATE POLICY panne_pieces_write_maintenance ON public.panne_pieces FOR INSERT TO authenticated WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','manager','supervisor','shift_leader','technician']));
CREATE POLICY panne_pieces_update_maintenance ON public.panne_pieces FOR UPDATE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin','manager','supervisor','shift_leader','technician'])) WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','manager','supervisor','shift_leader','technician']));
CREATE POLICY panne_pieces_delete_manager ON public.panne_pieces FOR DELETE TO authenticated USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));

CREATE POLICY engineering_stock_access_admin_read ON public.engineering_stock_access FOR SELECT TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin']));
CREATE POLICY engineering_stock_access_admin_write ON public.engineering_stock_access FOR ALL TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin']))
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin']));

CREATE POLICY engineering_stock_work_order_links_read ON public.engineering_stock_work_order_links FOR SELECT TO authenticated
 USING (private.is_company_member(company_id));
CREATE POLICY engineering_stock_work_order_links_insert ON public.engineering_stock_work_order_links FOR INSERT TO authenticated
 WITH CHECK (private.has_company_role(company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician','warehouse']));
CREATE POLICY engineering_stock_work_order_links_delete ON public.engineering_stock_work_order_links FOR DELETE TO authenticated
 USING (private.has_company_role(company_id,ARRAY['owner','admin','manager']));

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
 IF NOT private.has_company_role(v_pm.company_id,ARRAY['owner','admin','director','manager','supervisor','shift_leader','technician']) THEN RAISE EXCEPTION 'Accès refusé'; END IF;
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

REVOKE ALL ON FUNCTION public.capture_platform_audit_change() FROM PUBLIC,anon,authenticated;
