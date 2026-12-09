-- Personnel master data and unit mappings are administered centrally.
-- Non-admin maintenance users consume only the scope-filtered staff RPC.
drop policy if exists effectif_read_management on public.effectif;
create policy effectif_read_admin
on public.effectif
for select to authenticated
using (private.has_company_role(company_id,array['owner','admin']));

drop policy if exists effectif_update_management on public.effectif;
create policy effectif_update_admin
on public.effectif
for update to authenticated
using (private.has_company_role(company_id,array['owner','admin']))
with check (private.has_company_role(company_id,array['owner','admin']));

drop policy if exists effectif_unites_write_management on public.effectif_unites;
create policy effectif_unites_admin_all
on public.effectif_unites
for all to authenticated
using (private.has_company_role(company_id,array['owner','admin']))
with check (private.has_company_role(company_id,array['owner','admin']));
