-- User-authorized cleanup of the 12 identified test spare-part requests.
-- Preserve original stock movements; add exact adjustment_in reversals for the 9 test issues (12 units).
-- Mark all 12 test requests cancelled and reset their request-line approved/issued quantities.
do $block$
declare
  v_company uuid := '496c6d2b-df22-4859-af96-48196b0a39c3';
  v_request_count integer;
  v_out_count integer;
  v_out_qty numeric;
  v_unmatched integer;
begin
  select count(*) into v_request_count from public.spare_part_requests
  where company_id=v_company and id in (
    '6520efeb-d1b6-43c1-af67-6d98ba4479ad','0ab4a612-ab37-457e-9661-9191a525abfb',
    '11e89dfd-4f0d-4d2e-9e52-9c5a0abdf321','d4234786-3d7b-4dbe-974f-992781ac3efd',
    'a54c1438-db9c-41dc-b0aa-3864841cb144','6603deaa-2980-45be-b37f-e70bae19d10c',
    'a27952e1-fdd2-4405-9f6c-6fd2ca0387f5','435a5bca-532e-46be-8547-2122da143483',
    'a9b11080-005b-46fc-8220-96e92714a807','b061cdb3-9c59-4193-96f7-f9eced17f8d8',
    'dd3a886d-5e6f-4ef8-9f88-be8ad62bd90e','6ebd7811-d74b-497d-a2bb-c24d4da90657'
  );
  if v_request_count<>12 then raise exception 'Expected 12 test requests, found %',v_request_count; end if;

  select count(*),coalesce(sum(quantity),0) into v_out_count,v_out_qty
  from public.stock_movements
  where company_id=v_company and reference_type='spare_part_request'
    and movement_type='adjustment_out'
    and reference_id in (
      '0ab4a612-ab37-457e-9661-9191a525abfb','11e89dfd-4f0d-4d2e-9e52-9c5a0abdf321',
      'd4234786-3d7b-4dbe-974f-992781ac3efd','a54c1438-db9c-41dc-b0aa-3864841cb144',
      '6603deaa-2980-45be-b37f-e70bae19d10c','a27952e1-fdd2-4405-9f6c-6fd2ca0387f5',
      '435a5bca-532e-46be-8547-2122da143483','a9b11080-005b-46fc-8220-96e92714a807',
      'b061cdb3-9c59-4193-96f7-f9eced17f8d8'
    );
  if v_out_count<>9 or v_out_qty<>12 then raise exception 'Expected 9 issues / 12 units, found % / %',v_out_count,v_out_qty; end if;

  select count(*) into v_unmatched
  from public.stock_movements m
  left join public.spare_part_request_items i on i.company_id=m.company_id
    and i.request_id=m.reference_id and i.product_id=m.product_id and i.warehouse_id=m.warehouse_id
  where m.company_id=v_company and m.reference_type='spare_part_request'
    and m.movement_type='adjustment_out'
    and m.reference_id in (
      '0ab4a612-ab37-457e-9661-9191a525abfb','11e89dfd-4f0d-4d2e-9e52-9c5a0abdf321',
      'd4234786-3d7b-4dbe-974f-992781ac3efd','a54c1438-db9c-41dc-b0aa-3864841cb144',
      '6603deaa-2980-45be-b37f-e70bae19d10c','a27952e1-fdd2-4405-9f6c-6fd2ca0387f5',
      '435a5bca-532e-46be-8547-2122da143483','a9b11080-005b-46fc-8220-96e92714a807',
      'b061cdb3-9c59-4193-96f7-f9eced17f8d8'
    ) and i.id is null;
  if v_unmatched<>0 then raise exception 'Found % unmatched issue movements',v_unmatched; end if;

  insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,unit_cost,reference_type,reference_id,note,created_by,occurred_at,location_id)
  select m.company_id,m.product_id,m.warehouse_id,'adjustment_in',m.quantity,m.unit_cost,
    'test_request_reversal',m.id,
    'Test reversal — request '||r.request_number||' — original movement '||m.id,
    null,now(),m.location_id
  from public.stock_movements m
  join public.spare_part_requests r on r.company_id=m.company_id and r.id=m.reference_id
  where m.company_id=v_company and m.reference_type='spare_part_request' and m.movement_type='adjustment_out'
    and r.id in (
      '0ab4a612-ab37-457e-9661-9191a525abfb','11e89dfd-4f0d-4d2e-9e52-9c5a0abdf321',
      'd4234786-3d7b-4dbe-974f-992781ac3efd','a54c1438-db9c-41dc-b0aa-3864841cb144',
      '6603deaa-2980-45be-b37f-e70bae19d10c','a27952e1-fdd2-4405-9f6c-6fd2ca0387f5',
      '435a5bca-532e-46be-8547-2122da143483','a9b11080-005b-46fc-8220-96e92714a807',
      'b061cdb3-9c59-4193-96f7-f9eced17f8d8'
    )
    and not exists(select 1 from public.stock_movements rev where rev.company_id=m.company_id
      and rev.movement_type='adjustment_in' and rev.reference_type='test_request_reversal' and rev.reference_id=m.id);

  update public.spare_part_request_items set approved_quantity=0,issued_quantity=0
  where company_id=v_company and request_id in (
    '6520efeb-d1b6-43c1-af67-6d98ba4479ad','0ab4a612-ab37-457e-9661-9191a525abfb',
    '11e89dfd-4f0d-4d2e-9e52-9c5a0abdf321','d4234786-3d7b-4dbe-974f-992781ac3efd',
    'a54c1438-db9c-41dc-b0aa-3864841cb144','6603deaa-2980-45be-b37f-e70bae19d10c',
    'a27952e1-fdd2-4405-9f6c-6fd2ca0387f5','435a5bca-532e-46be-8547-2122da143483',
    'a9b11080-005b-46fc-8220-96e92714a807','b061cdb3-9c59-4193-96f7-f9eced17f8d8',
    'dd3a886d-5e6f-4ef8-9f88-be8ad62bd90e','6ebd7811-d74b-497d-a2bb-c24d4da90657'
  );
  update public.spare_part_requests set status='cancelled',
    rejection_reason='Annulée — données de test SOPHAL GMAO',updated_at=now()
  where company_id=v_company and id in (
    '6520efeb-d1b6-43c1-af67-6d98ba4479ad','0ab4a612-ab37-457e-9661-9191a525abfb',
    '11e89dfd-4f0d-4d2e-9e52-9c5a0abdf321','d4234786-3d7b-4dbe-974f-992781ac3efd',
    'a54c1438-db9c-41dc-b0aa-3864841cb144','6603deaa-2980-45be-b37f-e70bae19d10c',
    'a27952e1-fdd2-4405-9f6c-6fd2ca0387f5','435a5bca-532e-46be-8547-2122da143483',
    'a9b11080-005b-46fc-8220-96e92714a807','b061cdb3-9c59-4193-96f7-f9eced17f8d8',
    'dd3a886d-5e6f-4ef8-9f88-be8ad62bd90e','6ebd7811-d74b-497d-a2bb-c24d4da90657'
  );
end
$block$;
