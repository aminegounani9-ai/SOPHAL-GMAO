-- Remove an unvalidated RPC prototype. No application code calls this function.
drop function if exists public.save_org_structure_transaction(uuid,text,uuid,jsonb,uuid[],uuid[]);
