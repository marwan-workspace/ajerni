begin;

insert into auth.users(id) values
  ('eb110000-0000-4000-8000-000000000001'), ('eb110000-0000-4000-8000-000000000002'),
  ('eb110000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, role) values
  ('eb110000-0000-4000-8000-000000000001','Renewal owner','lessor'),
  ('eb110000-0000-4000-8000-000000000002','Renewal tenant','tenant'),
  ('eb110000-0000-4000-8000-000000000003','Renewal outsider','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('eb120000-0000-4000-8000-000000000001','eb110000-0000-4000-8000-000000000001',
  'Renewal fixture','Amman','Synthetic address','rent',350,'available');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,monthly_rent,
  start_date,end_date,status)
values ('eb130000-0000-4000-8000-000000000001','eb120000-0000-4000-8000-000000000001',
  'eb110000-0000-4000-8000-000000000001','eb110000-0000-4000-8000-000000000002',
  'rent',350,350,current_date-20,current_date+3,'active');

set local role authenticated;
select set_config('request.jwt.claim.sub','eb110000-0000-4000-8000-000000000001',true);
do $$
declare
  contract constant uuid := 'eb130000-0000-4000-8000-000000000001';
  request constant uuid := 'eb140000-0000-4000-8000-000000000001';
  proposal uuid;
begin
  begin
    perform public.propose_lease_renewal(contract,request,current_date+3,current_date+4,current_date+20,'350.2551');
    raise exception 'Invalid rent was accepted';
  exception when check_violation then null;
  end;
  proposal := public.propose_lease_renewal(contract,request,current_date+3,current_date+4,current_date+20,'355.120');
  if proposal <> public.propose_lease_renewal(contract,request,current_date+3,current_date+4,current_date+20,'355.12')
  then raise exception 'Retry did not return the same ID'; end if;
  perform set_config('renewal.proposal',proposal::text,true);
  begin
    perform public.respond_to_lease_renewal(contract,proposal,'agreed');
    raise exception 'Proposer approved their own terms';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.propose_lease_renewal(contract,gen_random_uuid(),current_date+3,current_date+5,current_date+30,'360.00');
    raise exception 'Concurrent proposal slot was available';
  exception when raise_exception then
    if sqlerrm <> 'Lease or proposal changed' then raise; end if;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','eb110000-0000-4000-8000-000000000003',true);
do $$ begin
  begin
    perform public.read_lease_renewal('eb130000-0000-4000-8000-000000000001');
    raise exception 'Outsider read proposals';
  exception when no_data_found then null;
  end;
end $$;

reset role;
update public.contracts set end_date=current_date+4 where id='eb130000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub','eb110000-0000-4000-8000-000000000002',true);
do $$
declare
  contract constant uuid := 'eb130000-0000-4000-8000-000000000001';
  proposal constant uuid := current_setting('renewal.proposal')::uuid;
begin
  begin
    perform public.respond_to_lease_renewal(contract,proposal,'agreed');
    raise exception 'Stale proposal was approved';
  exception when raise_exception then
    if sqlerrm <> 'Lease or proposal changed' then raise; end if;
  end;
end;
$$;

reset role;
update public.contracts set end_date=current_date+3 where id='eb130000-0000-4000-8000-000000000001';
set local role authenticated;
do $$
declare
  contract constant uuid := 'eb130000-0000-4000-8000-000000000001';
  proposal constant uuid := current_setting('renewal.proposal')::uuid;
  state jsonb;
begin
  state := public.read_lease_renewal(contract);
  if state->'canPropose' is distinct from 'false'::jsonb
     or state->'canRespond' is distinct from 'true'::jsonb
     or state#>>'{proposal,monthlyRentJod}' is distinct from '355.120' then
    raise exception 'Counterparty could not see exact terms';
  end if;
  perform public.respond_to_lease_renewal(contract,proposal,'agreed');
  perform public.respond_to_lease_renewal(contract,proposal,'agreed');
  state := public.read_lease_renewal(contract);
  if state#>>'{proposal,status}' is distinct from 'agreed'
     or state->'canPropose' is distinct from 'false'::jsonb
     or state->'canRespond' is distinct from 'false'::jsonb then
    raise exception 'Response was not stored';
  end if;
  if not exists (select 1 from public.contracts where id=contract and end_date=current_date+3 and monthly_rent=350) then
    raise exception 'Original contract was changed';
  end if;
end;
$$;
rollback;
