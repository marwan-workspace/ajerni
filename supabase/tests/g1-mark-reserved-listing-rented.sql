begin;

insert into auth.users(id) values
  ('ec110000-0000-4000-8000-000000000001'),('ec110000-0000-4000-8000-000000000002'),
  ('ec110000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,role,is_verified) values
  ('ec110000-0000-4000-8000-000000000001','Listing owner','lessor',false),
  ('ec110000-0000-4000-8000-000000000002','Listing tenant','tenant',true),
  ('ec110000-0000-4000-8000-000000000003','Listing moderator','admin',true);
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('ec120000-0000-4000-8000-000000000001','ec110000-0000-4000-8000-000000000001',
  'Reserved fixture','Amman','Synthetic address','rent',350,'reserved');
insert into public.rental_offers(id,property_id,bidder_id,lessor_id,offered_price,proposed_start_date)
values ('ec130000-0000-4000-8000-000000000001','ec120000-0000-4000-8000-000000000001',
  'ec110000-0000-4000-8000-000000000002','ec110000-0000-4000-8000-000000000001',350,current_date-3);
insert into public.offer_revisions(offer_id,revision,proposer_id,monthly_rent,starts_on)
values ('ec130000-0000-4000-8000-000000000001',1,'ec110000-0000-4000-8000-000000000002',350,current_date-3);
update public.rental_offers set status='accepted',accepted_revision=1
where id='ec130000-0000-4000-8000-000000000001';
insert into public.contracts(id,property_id,lessor_id,tenant_id,offer_id,accepted_offer_revision,
  agreement_type,total_agreed_price,start_date,status)
values ('ec140000-0000-4000-8000-000000000001','ec120000-0000-4000-8000-000000000001',
  'ec110000-0000-4000-8000-000000000001','ec110000-0000-4000-8000-000000000002',
  'ec130000-0000-4000-8000-000000000001',1,'rent',350,current_date-3,'draft');
insert into ajerni_internal.listing_discovery(property_id,neighborhood,latitude_e2,longitude_e2)
values ('ec120000-0000-4000-8000-000000000001','Abdoun',3196,3592);

set local role authenticated;
select set_config('request.jwt.claim.sub','ec110000-0000-4000-8000-000000000001',true);
do $$ begin
  begin
    perform public.mark_owned_property_rented('ec120000-0000-4000-8000-000000000001');
    raise exception 'Unverified owner could update status';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
update public.profiles set is_verified=true where id='ec110000-0000-4000-8000-000000000001';

set local role authenticated;
do $$ begin
  begin
    perform public.mark_owned_property_rented('ec120000-0000-4000-8000-000000000001');
    raise exception 'Draft agreement authorized marking rented';
  exception when raise_exception then
    if sqlerrm <> 'No matching current active rental agreement' then raise; end if;
  end;
end $$;
reset role;
update public.contracts set status='active' where id='ec140000-0000-4000-8000-000000000001';

set local role authenticated;
select set_config('request.jwt.claim.sub','ec110000-0000-4000-8000-000000000003',true);
do $$ begin
  begin
    perform public.mark_owned_property_rented('ec120000-0000-4000-8000-000000000001');
    raise exception 'Unrelated staff marked listing as rented';
  exception when no_data_found then null;
  end;
end $$;
select set_config('request.jwt.claim.sub','ec110000-0000-4000-8000-000000000001',true);
select public.mark_owned_property_rented('ec120000-0000-4000-8000-000000000001');
select public.mark_owned_property_rented('ec120000-0000-4000-8000-000000000001');
do $$ begin
  if (select status from public.read_owned_properties(null,'ec120000-0000-4000-8000-000000000001',null,1)) <> 'rented'
  then raise exception 'Owner did not see rented status'; end if;
end $$;
set local role anon;
do $$ begin
  if exists(select 1 from public.search_available_properties('ec120000-0000-4000-8000-000000000001',
      null,1,null,'rent',null,null,null,null,null,null,null))
    or exists(select 1 from public.search_available_properties('ec120000-0000-4000-8000-000000000001',
      null,1,null,'rent',null,null,null,null,3196,3592,5))
  then raise exception 'Rented listing was public'; end if;
end $$;
rollback;
