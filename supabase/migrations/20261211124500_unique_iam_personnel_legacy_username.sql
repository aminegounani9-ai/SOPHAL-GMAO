create unique index if not exists iam_personnel_company_legacy_username_ci_uidx
on public.iam_personnel(company_id,lower(btrim(legacy_username)))
where nullif(btrim(legacy_username),'') is not null;
