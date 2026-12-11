do $$
declare v_def text;v_old text;v_new text;
begin
 v_def:=pg_get_functiondef('private.list_spare_part_requester_scopes(uuid)'::regprocedure);
 v_old:=$old$exists(select 1 from public.company_members owner_m where owner_m.company_id=p_company_id and owner_m.user_id=auth.uid() and owner_m.is_active and owner_m.role='owner')$old$;
 v_new:=$new$private.iam_is_owner(p_company_id,auth.uid())$new$;
 if position(v_old in v_def)=0 then raise exception 'list_spare_part_requester_scopes Owner check missing';end if;
 execute replace(v_def,v_old,v_new);
end $$;
