-- Harden stock transfer mutations: only audited RPCs may change transfer headers and lines.
-- Preserve existing transfer history; this migration changes permissions and function execution only.

ALTER FUNCTION public.approve_stock_transfer(uuid, uuid) SECURITY DEFINER;
ALTER FUNCTION public.dispatch_stock_transfer(uuid, uuid) SECURITY DEFINER;
ALTER FUNCTION public.receive_stock_transfer(uuid, uuid, jsonb) SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.approve_stock_transfer(p_company_id uuid, p_transfer_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare v record;
begin
 if auth.uid() is null then raise exception 'Approbation réservée au responsable' using errcode='42501'; end if;
 if not private.has_module_permission(p_company_id, array['transfers']::text[], 'approve') then
  raise exception 'Permission module transfert requise pour approuver' using errcode='42501';
 end if;
 select * into v from public.stock_transfers where id=p_transfer_id and company_id=p_company_id for update;
 if not found or v.status<>'draft' then raise exception 'Transfert introuvable ou déjà traité'; end if;
 if not private.can_access_warehouse(p_company_id,v.source_warehouse_id,'approve') then raise exception 'Droit de validation requis sur le magasin source' using errcode='42501'; end if;
 update public.stock_transfers set status='approved',approved_by=auth.uid(),approved_at=now() where id=p_transfer_id;
 insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
 values(p_company_id,v.created_by,auth.uid(),'stock_transfer_approved','Transfert approuvé','Le transfert '||v.transfer_number||' a été approuvé.','stock_transfer',p_transfer_id);
 return p_transfer_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.dispatch_stock_transfer(p_company_id uuid, p_transfer_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare v record; it record; v_stock numeric;
begin
 if auth.uid() is null then raise exception 'Accès magasin requis' using errcode='42501'; end if;
 if not private.has_module_permission(p_company_id, array['transfers']::text[], 'transfer') then
  raise exception 'Permission module transfert requise pour expédier' using errcode='42501';
 end if;
 select * into v from public.stock_transfers where id=p_transfer_id and company_id=p_company_id for update;
 if not found or v.status<>'approved' then raise exception 'Le transfert doit être approuvé avant expédition'; end if;
 if not private.can_access_warehouse(p_company_id,v.source_warehouse_id,'transfer') then raise exception 'Droit de transfert requis sur le magasin source' using errcode='42501'; end if;
 for it in select * from public.stock_transfer_items where transfer_id=p_transfer_id and company_id=p_company_id for update loop
  select coalesce(sum(case when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity else 0 end),0)
  into v_stock from public.stock_movements where company_id=p_company_id and product_id=it.product_id and warehouse_id=v.source_warehouse_id;
  if v_stock<it.quantity then raise exception 'Stock insuffisant pour le produit %',it.product_id; end if;
  insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,unit_cost,reference_type,reference_id,note,created_by)
  values(p_company_id,it.product_id,v.source_warehouse_id,'transfer_out',it.quantity,it.unit_cost,'stock_transfer',p_transfer_id,'Expédition transfert '||v.transfer_number,auth.uid());
 end loop;
 update public.stock_transfers set status='in_transit',dispatched_by=auth.uid(),dispatched_at=now() where id=p_transfer_id;
 insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
 values(p_company_id,v.created_by,auth.uid(),'stock_transfer_dispatched','Transfert expédié','Le transfert '||v.transfer_number||' est en transit.','stock_transfer',p_transfer_id);
 return p_transfer_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.receive_stock_transfer(p_company_id uuid, p_transfer_id uuid, p_lines jsonb)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare v record; ln jsonb; it record; q numeric; v_all boolean;
begin
 if auth.uid() is null then raise exception 'Accès magasin requis' using errcode='42501'; end if;
 if not private.has_module_permission(p_company_id, array['transfers']::text[], 'receive') then
  raise exception 'Permission module transfert requise pour réceptionner' using errcode='42501';
 end if;
 select * into v from public.stock_transfers where id=p_transfer_id and company_id=p_company_id for update;
 if not found or v.status not in ('in_transit','partially_received') then raise exception 'Transfert non disponible pour réception'; end if;
 if not private.can_access_warehouse(p_company_id,v.destination_warehouse_id,'receive') then raise exception 'Droit de réception requis sur le magasin destination' using errcode='42501'; end if;
 if jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Lignes de réception manquantes'; end if;
 for ln in select value from jsonb_array_elements(p_lines) loop
  select * into it from public.stock_transfer_items where id=(ln->>'item_id')::uuid and transfer_id=p_transfer_id and company_id=p_company_id for update;
  if not found then raise exception 'Ligne transfert introuvable'; end if;
  q:=(ln->>'quantity')::numeric;
  if q<=0 or it.received_quantity+q>it.quantity then raise exception 'Quantité reçue invalide'; end if;
  insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,unit_cost,reference_type,reference_id,note,created_by)
  values(p_company_id,it.product_id,v.destination_warehouse_id,'transfer_in',q,it.unit_cost,'stock_transfer',p_transfer_id,'Réception transfert '||v.transfer_number,auth.uid());
  update public.stock_transfer_items set received_quantity=received_quantity+q where id=it.id;
 end loop;
 select bool_and(received_quantity>=quantity) into v_all from public.stock_transfer_items where transfer_id=p_transfer_id and company_id=p_company_id;
 update public.stock_transfers set status=case when coalesce(v_all,false) then 'completed' else 'partially_received' end,
 received_by=auth.uid(),received_at=case when coalesce(v_all,false) then now() else received_at end where id=p_transfer_id;
 insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
 values(p_company_id,v.created_by,auth.uid(),'stock_transfer_received','Réception de transfert','Réception enregistrée pour le transfert '||v.transfer_number||'.','stock_transfer',p_transfer_id);
 return p_transfer_id;
end
$function$;

-- Prevent clients from bypassing the workflow RPCs with direct row updates.
REVOKE UPDATE ON TABLE public.stock_transfers FROM authenticated;
REVOKE UPDATE ON TABLE public.stock_transfer_items FROM authenticated;
REVOKE UPDATE (id, company_id, transfer_id, product_id, quantity, unit_cost, received_quantity)
 ON TABLE public.stock_transfer_items FROM authenticated;

REVOKE ALL ON FUNCTION public.approve_stock_transfer(uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.dispatch_stock_transfer(uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.receive_stock_transfer(uuid, uuid, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.approve_stock_transfer(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dispatch_stock_transfer(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.receive_stock_transfer(uuid, uuid, jsonb) TO authenticated;
