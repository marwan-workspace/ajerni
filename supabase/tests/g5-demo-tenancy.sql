begin;
do $$
declare
  owner_id_demo uuid := gen_random_uuid();
  renter uuid := gen_random_uuid();
  outsider uuid := gen_random_uuid();
  listing uuid := gen_random_uuid();
  offer uuid;
  lease uuid;
  v uuid;
  sha text;
  doc uuid;
  proposal uuid;
  child uuid;
  today date := (statement_timestamp() at time zone 'Asia/Amman')::date;
  first_end date := today + 90;
  actor uuid;
  challenge uuid;
begin
  if has_function_privilege('authenticated','public.activate_demo_tenancy(uuid,uuid,uuid,text)','execute')
     or has_function_privilege('anon','public.prepare_demo_renewal(uuid,uuid,uuid)','execute')
     or has_table_privilege('authenticated','ajerni_internal.demo_tenancy_activations','select')
  then raise exception 'Exposed demo RPC'; end if;
  insert into auth.users(id) values (owner_id_demo), (renter), (outsider);
  insert into public.profiles(id,full_name,phone_number,role,is_verified)
    values (owner_id_demo,'Demo owner','demo-owner','lessor',true),
      (renter,'Demo renter','demo-renter','tenant',false),(outsider,'Other','demo-other','tenant',false);
  insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
    values(listing,owner_id_demo,'Demo listing','Amman','Synthetic','rent',350,'available');
  perform set_config('request.jwt.claim.sub',renter::text,true);
  offer := (public.write_rental_offer(gen_random_uuid(),'create',listing,
    p_monthly_rent => '345.001',p_starts_on => today)->>'id')::uuid;
  perform set_config('request.jwt.claim.sub',owner_id_demo::text,true);
  perform public.write_rental_offer(gen_random_uuid(),'accept',p_offer_id => offer,p_expected_revision => 1);
  lease := public.draft_contract_from_offer(offer);
  select id into strict v from public.contract_versions where contract_id = lease;
  if not exists(select 1 from public.contract_versions where id = v and monthly_rent = 345.001)
  then raise exception 'Accepted offer lost fils'; end if;
  v := public.propose_contract_version(lease,v,gen_random_uuid(),'350.251',today,first_end);
  foreach actor in array array[owner_id_demo, renter] loop
    perform set_config('request.jwt.claim.sub',actor::text,true);
    perform public.record_contract_version_review(lease,v,'approved');
  end loop;
  select sha256 into strict sha from public.contract_demo_review_copies where version_id = v;
  if not exists (select 1 from public.contract_demo_review_copies where version_id = v
      and snapshot_text::jsonb->>'monthlyRentJod' = '350.251')
  then raise exception 'Review copy lost fils'; end if;
  begin
    perform public.activate_demo_tenancy(lease,v,owner_id_demo,sha);
    raise exception 'Unsigned activation' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  foreach actor in array array[owner_id_demo, renter] loop
    challenge := gen_random_uuid();
    perform public.issue_demo_signing_challenge(lease,v,actor,sha,challenge,repeat('a',64));
    if not public.confirm_demo_signing_challenge(lease,v,actor,sha,challenge,repeat('a',64),true)
      then raise exception 'Signing failed'; end if;
  end loop;
  doc := (public.reserve_demo_agreement_document(lease,v,renter,sha)->>'id')::uuid;
  perform public.issue_demo_agreement_document(lease,v,renter,sha,doc,encode(convert_to('%PDF-demo','UTF8'),'base64'));
  foreach actor in array array[outsider, renter] loop
    begin
      perform public.activate_demo_tenancy(lease,v,actor,sha);
      raise exception 'Non-owner activated';
    exception when no_data_found then null;
    end;
  end loop;
  begin
    perform public.activate_demo_tenancy(lease,v,owner_id_demo,repeat('0',64));
    raise exception 'Wrong hash activated' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  perform public.activate_demo_tenancy(lease,v,owner_id_demo,sha);
  perform public.activate_demo_tenancy(lease,v,owner_id_demo,sha);
  if not exists (select 1 from public.contracts where id = lease and status = 'active'
      and end_date = first_end and monthly_rent = 350.251)
    or not exists (select 1 from public.properties where id = listing and status = 'rented')
    or (select count(*) from public.notifications where kind = 'demo_tenancy_active' and resource_id = lease) <> 2
  then raise exception 'Activation did not promote exact revision or delivery duplicated'; end if;
  perform set_config('request.jwt.claim.sub',owner_id_demo::text,true);
  perform public.create_rent_charge(lease,gen_random_uuid(),today);
  if not exists(select 1 from public.rent_charges where contract_id = lease and amount_jod = 350.251)
  then raise exception 'Simulated rent charge lost fils'; end if;
  perform set_config('request.jwt.claim.sub',renter::text,true);
  proposal := public.propose_lease_renewal(lease,gen_random_uuid(),first_end,first_end+1,first_end+100,'360.759');
  begin
    perform public.prepare_demo_renewal(lease,proposal,renter);
    raise exception 'Pending proposal progressed' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  perform set_config('request.jwt.claim.sub',owner_id_demo::text,true);
  perform public.respond_to_lease_renewal(lease,proposal,'agreed');
  begin
    perform public.prepare_demo_renewal(lease,proposal,outsider);
    raise exception 'Outsider created renewal';
  exception when no_data_found then null;
  end;
  child := public.prepare_demo_renewal(lease,proposal,renter);
  if child is distinct from public.prepare_demo_renewal(lease,proposal,owner_id_demo)
     or public.draft_contract_from_offer(offer) is distinct from lease
     or not exists(select 1 from public.contract_versions where contract_id = child and monthly_rent = 360.759)
     or not exists(select 1 from public.contracts where id = lease and status = 'active' and end_date = first_end)
  then raise exception 'Renewal retry changed original or duplicated draft'; end if;
  select id into strict v from public.contract_versions where contract_id = child;
  begin
    perform public.propose_contract_version(child,v,gen_random_uuid(),'362',first_end,first_end+50);
    raise exception 'Overlapping renewal terms entered review';
  exception when check_violation then null;
  end;
  begin
    update public.contracts set end_date = first_end + 1 where id = lease;
    perform public.propose_contract_version(child,v,gen_random_uuid(),'362',first_end+2,first_end+50);
    raise exception 'Stale parent terms accepted' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  foreach actor in array array[owner_id_demo, renter] loop
    perform set_config('request.jwt.claim.sub',actor::text,true);
    perform public.record_contract_version_review(child,v,'approved');
  end loop;
  select sha256 into strict sha from public.contract_demo_review_copies where version_id = v;
  begin
    perform public.activate_demo_tenancy(child,v,owner_id_demo,sha);
    raise exception 'Future activation' using errcode = 'XX000';
  exception when raise_exception then null;
  end;

  -- Advance the synthetic timeline by seeding the predecessor as ended.
  -- A new reviewed version models a revised start on the current day.
  update public.contracts set start_date = today - 100, end_date = today - 1 where id = lease;
  update ajerni_internal.lease_renewal_requests set base_end_date = today - 1 where id = proposal;
  v := public.propose_contract_version(child,v,gen_random_uuid(),'361.500',today,today+100);
  foreach actor in array array[owner_id_demo, renter] loop
    perform set_config('request.jwt.claim.sub',actor::text,true);
    perform public.record_contract_version_review(child,v,'approved');
  end loop;
  select sha256 into strict sha from public.contract_demo_review_copies where version_id = v;
  update ajerni_internal.demo_signing_challenges set issued_at = now() - interval '2 minutes'
    where contract_id = lease;
  foreach actor in array array[owner_id_demo, renter] loop
    challenge := gen_random_uuid();
    perform public.issue_demo_signing_challenge(child,v,actor,sha,challenge,repeat('b',64));
    if not public.confirm_demo_signing_challenge(child,v,actor,sha,challenge,repeat('b',64),true)
      then raise exception 'Renewal signing failed'; end if;
  end loop;
  doc := (public.reserve_demo_agreement_document(child,v,renter,sha)->>'id')::uuid;
  perform public.issue_demo_agreement_document(child,v,renter,sha,doc,encode(convert_to('%PDF-renewal','UTF8'),'base64'));
  perform public.activate_demo_tenancy(child,v,owner_id_demo,sha);
  perform public.activate_demo_tenancy(child,v,owner_id_demo,sha);
  if not exists(select 1 from public.contracts where id = lease and status = 'completed' and monthly_rent = 350.251)
    or not exists(select 1 from public.contracts where id = child and status = 'active' and monthly_rent = 361.50)
    or (select count(*) from ajerni_internal.demo_tenancy_activations where actor_id = owner_id_demo) <> 2
  then raise exception 'Renewal activation changed history or duplicated events'; end if;
end;
$$;
rollback;
