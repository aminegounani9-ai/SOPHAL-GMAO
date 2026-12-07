-- Create site-specific Quality services and attach the three existing units.
-- Propagate the authoritative unit service to equipment in those units only.
do $$
declare
  v_company uuid := '496c6d2b-df22-4859-af96-48196b0a39c3';
  v_site_01 uuid := '2bc2f1d3-c563-4ea9-baba-22621af7a762';
  v_site_02 uuid := '9b083090-59f9-4579-933e-e250e00caffd';
  v_micro_s01 uuid;
  v_micro_s02 uuid;
  v_qc_s01 uuid;
begin
  insert into public.org_services (company_id, site_id, code, name, description, is_active)
  values (v_company, v_site_01, 'MICROBIOLOGIE', 'Microbiologie', 'Service de microbiologie - Site 01', true)
  on conflict (company_id, site_id, code)
  do update set name = excluded.name, description = excluded.description, is_active = true;

  select id into v_micro_s01
  from public.org_services
  where company_id=v_company and site_id=v_site_01 and code='MICROBIOLOGIE';

  insert into public.org_services (company_id, site_id, code, name, description, is_active)
  values (v_company, v_site_02, 'MICROBIOLOGIE', 'Microbiologie', 'Service de microbiologie - Site 02', true)
  on conflict (company_id, site_id, code)
  do update set name = excluded.name, description = excluded.description, is_active = true;

  select id into v_micro_s02
  from public.org_services
  where company_id=v_company and site_id=v_site_02 and code='MICROBIOLOGIE';

  insert into public.org_services (company_id, site_id, code, name, description, is_active)
  values (v_company, v_site_01, 'QC', 'Contrôle Qualité (QC)', 'Service Contrôle Qualité - Site 01', true)
  on conflict (company_id, site_id, code)
  do update set name = excluded.name, description = excluded.description, is_active = true;

  select id into v_qc_s01
  from public.org_services
  where company_id=v_company and site_id=v_site_01 and code='QC';

  update public.org_units
  set service_id = case id
    when 'fb04f256-7e86-4a86-adf7-3915e69dce0d'::uuid then v_micro_s01
    when '0914cc93-b7aa-4d62-8f29-46165b1d2aba'::uuid then v_micro_s02
    when 'eaf53ee9-a050-4592-a8df-323aea2b7676'::uuid then v_qc_s01
  end,
  updated_at = now()
  where company_id=v_company
    and id in (
      'fb04f256-7e86-4a86-adf7-3915e69dce0d',
      '0914cc93-b7aa-4d62-8f29-46165b1d2aba',
      'eaf53ee9-a050-4592-a8df-323aea2b7676'
    );

  update public.org_equipment e
  set service_id = u.service_id,
      updated_at = now()
  from public.org_units u
  where e.company_id=v_company
    and u.company_id=e.company_id
    and u.id=e.unit_id
    and u.id in (
      'fb04f256-7e86-4a86-adf7-3915e69dce0d',
      '0914cc93-b7aa-4d62-8f29-46165b1d2aba',
      'eaf53ee9-a050-4592-a8df-323aea2b7676'
    )
    and e.service_id is distinct from u.service_id;
end $$;
