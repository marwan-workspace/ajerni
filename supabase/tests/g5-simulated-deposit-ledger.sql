begin;

insert into auth.users(id) values
  ('ed310000-0000-4000-8000-000000000001'),('ed310000-0000-4000-8000-000000000002'),('ed310000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,role) values
  ('ed310000-0000-4000-8000-000000000001','Deposit lessor','lessor'),
  ('ed310000-0000-4000-8000-000000000002','Deposit tenant','tenant'),
  ('ed310000-0000-4000-8000-000000000003','Deposit outsider','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status) values
  ('ed311000-0000-4000-8000-000000000001','ed310000-0000-4000-8000-000000000001',
    'Deposit fixture','Amman','Synthetic address','rent',350,'rented');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,end_date,status) values
  ('ed312000-0000-4000-8000-000000000001','ed311000-0000-4000-8000-000000000001','ed310000-0000-4000-8000-000000000001',
    'ed310000-0000-4000-8000-000000000002','rent',4200,'2026-01-01','2026-12-31','active'),
  ('ed312000-0000-4000-8000-000000000002','ed311000-0000-4000-8000-000000000001','ed310000-0000-4000-8000-000000000001',
    'ed310000-0000-4000-8000-000000000002','rent',4200,'2027-01-01','2027-12-31','active');

select set_config('fixture.deposit_contract','ed312000-0000-4000-8000-000000000001',true);
select set_config('fixture.deposit_other','ed312000-0000-4000-8000-000000000002',true);
do $$ begin
  if has_table_privilege('authenticated','ajerni_internal.simulated_deposit_events','SELECT,INSERT,UPDATE,DELETE')
     or has_schema_privilege('authenticated','ajerni_internal','usage')
     or has_function_privilege('anon','public.read_simulated_deposit(uuid,integer)','execute') then
    raise exception 'Private ledger permissions are too broad';
  end if;
end; $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000001',true);

do $$
declare
  rental uuid := current_setting('fixture.deposit_contract')::uuid;
  other uuid := current_setting('fixture.deposit_other')::uuid;
  proposal uuid;
  revised uuid;
  held uuid;
  settlement uuid;
  revised_settlement uuid;
  snapshot jsonb;
begin
  snapshot := public.read_simulated_deposit(rental);
  if snapshot->>'state' is distinct from 'empty' or snapshot->'actions' is distinct from '["propose_hold"]'::jsonb then
    raise exception 'Initial deposit state or privileges were wrong';
  end if;
  perform public.record_simulated_deposit(rental,'ed313000-0000-4000-8000-000000000001','propose_hold',null,345125,null);
  proposal := (public.read_simulated_deposit(rental)->>'latestEventId')::uuid;
  begin
    perform public.record_simulated_deposit(rental,gen_random_uuid(),'confirm_hold',proposal,null,null);
    raise exception 'Lessor confirmed their own proposal' using errcode='XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.record_simulated_deposit(other,'ed313000-0000-4000-8000-000000000001','propose_hold',null,345125,null);
    raise exception 'Request key worked in another agreement' using errcode='XX000';
  exception when raise_exception then null;
  end;

  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000002',true);
  if public.read_simulated_deposit(rental)->'actions' is distinct from '["confirm_hold","dispute_hold"]'::jsonb then
    raise exception 'Tenant was not offered the appropriate actions';
  end if;
  perform public.record_simulated_deposit(rental,gen_random_uuid(),'dispute_hold',proposal,null,'Please check the fixture amount.');
  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000001',true);
  revised := (public.read_simulated_deposit(rental)->>'latestEventId')::uuid;
  perform public.record_simulated_deposit(rental,gen_random_uuid(),'propose_hold',revised,345126,null);
  revised := (public.read_simulated_deposit(rental)->>'latestEventId')::uuid;
  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000002',true);
  begin
    perform public.record_simulated_deposit(rental,gen_random_uuid(),'confirm_hold',proposal,null,null);
    raise exception 'Tenant approved a stale amount' using errcode='XX000';
  exception when raise_exception then null;
  end;
  perform public.record_simulated_deposit(rental,'ed313000-0000-4000-8000-000000000002','confirm_hold',revised,null,null);
  snapshot := public.read_simulated_deposit(rental);
  if snapshot->>'state' is distinct from 'held' or snapshot->>'amountJod' is distinct from '345.126' then
    raise exception 'Hold or exact JOD amount was not saved';
  end if;
  held := (snapshot->>'latestEventId')::uuid;

  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000001',true);
  begin
    perform public.record_simulated_deposit(rental,gen_random_uuid(),'propose_settlement',held,345127,null);
    raise exception 'Excessive return worked' using errcode='XX000';
  exception when check_violation then null;
  end;
  begin
    perform public.record_simulated_deposit(rental,gen_random_uuid(),'propose_settlement',held,335010,'   ');
    raise exception 'Deduction was proposed without a reason' using errcode='XX000';
  exception when check_violation then null;
  end;
  perform public.record_simulated_deposit(rental,gen_random_uuid(),'propose_settlement',held,335010,'Synthetic deduction');
  settlement := (public.read_simulated_deposit(rental)->>'latestEventId')::uuid;

  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000002',true);
  perform public.record_simulated_deposit(rental,gen_random_uuid(),'dispute_settlement',settlement,null,'Synthetic disagreement');
  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000001',true);
  revised_settlement := (public.read_simulated_deposit(rental)->>'latestEventId')::uuid;
  perform public.record_simulated_deposit(rental,gen_random_uuid(),'propose_settlement',revised_settlement,340005,'Revised fixture deduction');
  revised_settlement := (public.read_simulated_deposit(rental)->>'latestEventId')::uuid;
  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000002',true);
  perform public.record_simulated_deposit(rental,gen_random_uuid(),'confirm_settlement',revised_settlement,null,null);
  perform public.record_simulated_deposit(rental,'ed313000-0000-4000-8000-000000000002','confirm_hold',revised,null,null);
  snapshot := public.read_simulated_deposit(rental);
  if snapshot->>'state' is distinct from 'deducted' or snapshot->>'returnJod' is distinct from '340.005'
     or snapshot->'actions' is distinct from '[]'::jsonb or jsonb_array_length(snapshot->'events') <> 8 then
    raise exception 'Settlement, dispute, or later retry produced incorrect history';
  end if;
  if jsonb_array_length(public.read_simulated_deposit(rental,5)->'events') <> 4 then
    raise exception 'Deposit history cursor skipped or duplicated events';
  end if;

  perform set_config('request.jwt.claim.sub','ed310000-0000-4000-8000-000000000003',true);
  begin
    perform public.read_simulated_deposit(rental);
    raise exception 'Outsider saw deposit evidence' using errcode='XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.record_simulated_deposit(rental,gen_random_uuid(),'propose_hold',null,1000,null);
    raise exception 'Outsider wrote a deposit event' using errcode='XX000';
  exception when no_data_found then null;
  end;
end;
$$;

rollback;
