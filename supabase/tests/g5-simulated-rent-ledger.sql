begin;

insert into auth.users(id) values
  ('ed180000-0000-4000-8000-000000000001'),('ed180000-0000-4000-8000-000000000002'),('ed180000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,role) values
  ('ed180000-0000-4000-8000-000000000001','Ledger owner','lessor'),
  ('ed180000-0000-4000-8000-000000000002','Ledger tenant','tenant'),
  ('ed180000-0000-4000-8000-000000000003','Ledger outsider','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status) values
  ('ed181000-0000-4000-8000-000000000001','ed180000-0000-4000-8000-000000000001','Ledger fixture','Amman','Synthetic address','rent',355,'rented');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,monthly_rent,start_date,end_date,status) values
  ('ed182000-0000-4000-8000-000000000001','ed181000-0000-4000-8000-000000000001','ed180000-0000-4000-8000-000000000001',
    'ed180000-0000-4000-8000-000000000002','rent',4203,350.25,'2026-01-01','2026-12-31','active');

set local role authenticated;
select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000001',true);
select set_config('fixture.rent_charge',public.create_rent_charge('ed182000-0000-4000-8000-000000000001',
  'ed183000-0000-4000-8000-000000000001','2026-02-10')::text,true);
do $$ begin
  if public.create_rent_charge('ed182000-0000-4000-8000-000000000001','ed183000-0000-4000-8000-000000000001','2026-02-10')
      is distinct from current_setting('fixture.rent_charge')::uuid
    or (select amount_jod from public.rent_charges) <> 350.25 or has_table_privilege(current_user,'public.rent_charges','update') then
    raise exception 'Charge replay, immutable terms or contract amount failed';
  end if;
  begin
    perform public.create_rent_charge('ed182000-0000-4000-8000-000000000001','ed183000-0000-4000-8000-000000000002','2026-02-11');
    raise exception 'A second monthly charge was allowed' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.create_rent_charge('ed182000-0000-4000-8000-000000000001','ed183000-0000-4000-8000-000000000002','2027-02-11');
    raise exception 'An out-of-contract charge was allowed' using errcode='XX000';
  exception when check_violation then null;
  end;
  begin
    perform public.record_simulated_rent_event(current_setting('fixture.rent_charge')::uuid,'ed183000-0000-4000-8000-000000000003','reconciled');
    raise exception 'Reconciled without simulation first' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.record_simulated_rent_event(current_setting('fixture.rent_charge')::uuid,'ed183000-0000-4000-8000-000000000003','payment_simulated');
    raise exception 'Owner simulated a tenant payment' using errcode='XX000';
  exception when no_data_found then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000002',true);
select public.record_simulated_rent_event(current_setting('fixture.rent_charge')::uuid,'ed183000-0000-4000-8000-000000000004','payment_simulated');
select public.record_simulated_rent_event(current_setting('fixture.rent_charge')::uuid,'ed183000-0000-4000-8000-000000000004','payment_simulated');
select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000001',true);
select public.record_simulated_rent_event(current_setting('fixture.rent_charge')::uuid,'ed183000-0000-4000-8000-000000000003','reconciled');
do $$ begin
  if (select count(*) from public.rent_charges) <> 1 or (select count(*) from public.rent_charge_events) <> 2 then
    raise exception 'Rent event replay duplicated ledger history';
  end if;
end; $$;
select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000003',true);
do $$ begin
  if exists(select 1 from public.rent_charges) or exists(select 1 from public.rent_charge_events) then
    raise exception 'Outsider saw lease finances';
  end if;
end; $$;

-- A CliQ demo stays local and shares the same once-only payment history.
select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000001',true);
select set_config('fixture.cliq_charge',public.create_rent_charge('ed182000-0000-4000-8000-000000000001',
  'ed183000-0000-4000-8000-000000000010','2026-03-10')::text,true);
do $$ begin
  if (select payment_method from public.rent_charge_events where charge_id=current_setting('fixture.rent_charge')::uuid
    and action='payment_simulated') is distinct from 'manual_demo' then
    raise exception 'Legacy simulated payment method was lost';
  end if;
  begin
    perform public.record_cliq_demo_payment(current_setting('fixture.cliq_charge')::uuid,gen_random_uuid());
    raise exception 'Lessor was allowed to simulate CliQ' using errcode='XX000';
  exception when no_data_found then null;
  end;
end; $$;
select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000002',true);
do $$
declare
  charge uuid := current_setting('fixture.cliq_charge')::uuid;
  retry_key uuid := 'ed183000-0000-4000-8000-000000000011';
begin
  perform public.record_cliq_demo_payment(charge,retry_key);
  perform public.record_cliq_demo_payment(charge,retry_key);
  begin
    perform public.record_simulated_rent_event(charge,retry_key,'payment_simulated');
    raise exception 'The same key accepted another source' using errcode='XX000';
  exception when raise_exception then null;
  end;
  if (select count(*) from public.rent_charge_events where charge_id=charge
    and payment_method='cliq_demo')<>1 then raise exception 'CliQ demo replay duplicated the payment'; end if;
end;
$$;
select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000003',true);
do $$ begin
  if exists(select from public.rent_charge_events) then raise exception 'Outsider saw the payment source'; end if;
  begin
    perform public.record_cliq_demo_payment(current_setting('fixture.cliq_charge')::uuid,gen_random_uuid());
    raise exception 'Outsider simulated CliQ' using errcode='XX000';
  exception when no_data_found then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000001',true);
select set_config('fixture.inactive_charge',public.create_rent_charge('ed182000-0000-4000-8000-000000000001',
  'ed183000-0000-4000-8000-000000000012','2026-04-10')::text,true);
reset role;
update public.contracts set status='completed' where id='ed182000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub','ed180000-0000-4000-8000-000000000002',true);
do $$ begin
  perform public.record_cliq_demo_payment(current_setting('fixture.cliq_charge')::uuid,
    'ed183000-0000-4000-8000-000000000011');
  begin
    perform public.record_cliq_demo_payment(current_setting('fixture.inactive_charge')::uuid,gen_random_uuid());
    raise exception 'An inactive rental accepted a new CliQ demo payment' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.record_simulated_rent_event(current_setting('fixture.inactive_charge')::uuid,
      gen_random_uuid(),'payment_simulated');
    raise exception 'An inactive rental accepted a new manual payment' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;

reset role;
do $$ begin
  if (select count(*) from public.notifications where kind='payment_due_reminder'
      and resource_id=current_setting('fixture.rent_charge')::uuid
      and recipient_id='ed180000-0000-4000-8000-000000000002') <> 1 then
    raise exception 'Expected one tenant reminder after rent charge retry';
  end if;
end; $$;
rollback;
