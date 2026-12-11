create table if not exists private.sophal_gmao_v2_pre_iam_custom_roles_20261211 as
select * from public.iam_roles where false;

insert into private.sophal_gmao_v2_pre_iam_custom_roles_20261211
select r.*
from public.iam_roles r
where r.company_id='496c6d2b-df22-4859-af96-48196b0a39c3'
  and r.role_kind='custom'
  and not exists(select 1 from private.sophal_gmao_v2_pre_iam_custom_roles_20261211 b where b.id=r.id);

revoke all on table private.sophal_gmao_v2_pre_iam_custom_roles_20261211 from public,anon,authenticated;

delete from public.iam_roles r
where r.company_id='496c6d2b-df22-4859-af96-48196b0a39c3'
  and r.role_kind='custom'
  and not exists(select 1 from public.iam_user_roles ur where ur.company_id=r.company_id and ur.role_id=r.id)
  and not exists(select 1 from public.iam_role_permissions rp where rp.company_id=r.company_id and rp.role_id=r.id);

do $$
begin
 if exists(select 1 from public.iam_roles where company_id='496c6d2b-df22-4859-af96-48196b0a39c3' and role_kind='custom') then
  raise exception 'Des rôles personnalisés importés restent liés à des utilisateurs ou permissions; arrêt du nettoyage.';
 end if;
end $$;
