-- Disposable fixture only. Apply the baseline and migrations first.
begin;

insert into auth.users (id) values
 ('10000000-0000-4000-8000-000000000010'),
 ('10000000-0000-4000-8000-000000000011'),
 ('10000000-0000-4000-8000-000000000012');
insert into public.profiles (id, full_name, phone_number, role)
values
 ('10000000-0000-4000-8000-000000000010', 'Offer owner fixture', 'fixture-10', 'lessor'),
 ('10000000-0000-4000-8000-000000000011', 'Offer bidder fixture', 'fixture-11', 'tenant'),
 ('10000000-0000-4000-8000-000000000012', 'Rival bidder fixture', 'fixture-12', 'tenant');
insert into public.properties
 (id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values (
 '20000000-0000-4000-8000-000000000010', '10000000-0000-4000-8000-000000000010',
 'Offer fixture', 'Amman', 'Synthetic address', 'rent', 350.00, 'available'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000011', true);
do $$
declare
  first jsonb;
  repeated jsonb;
  key uuid := '30000000-0000-4000-8000-000000000011';
  property uuid := '20000000-0000-4000-8000-000000000010';
begin
  first := public.write_rental_offer(key, 'create', property, p_monthly_rent => '345.250', p_starts_on => '2027-01-01');
  repeated := public.write_rental_offer(key, 'create', property, p_monthly_rent => '345.25', p_starts_on => '2027-01-01');
  if first <> repeated or first->>'revision' <> '1' or first->>'status' <> 'pending'
     or (select count(id) from public.rental_offers) <> 1 then
    raise exception 'Offer creation or retry assertion failed';
  end if;
  begin
    perform public.write_rental_offer(key, 'create', property, p_monthly_rent => '346.25', p_starts_on => '2027-01-01');
  exception when raise_exception then
    if sqlerrm <> 'Request key already used' then raise; end if;
    perform set_config('fixture.reused_key_rejected', 'yes', true);
  end;
  if current_setting('fixture.reused_key_rejected', true) is distinct from 'yes' then
    raise exception 'Reusing an idempotency key with changed terms was permitted';
  end if;
  perform set_config('fixture.offer', first->>'id', true);
end;
$$;

select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000012', true);
do $$
declare
  rival jsonb;
begin
  if exists (select 1 from public.rental_offers)
     or exists (select 1 from public.offer_revisions) then
    raise exception 'Unrelated bidder can read offer data';
  end if;
  rival := public.write_rental_offer(
    '30000000-0000-4000-8000-000000000012', 'create',
    '20000000-0000-4000-8000-000000000010',
    p_monthly_rent => '340', p_starts_on => '2027-01-01'
  );
  perform set_config('fixture.rival_offer', rival->>'id', true);
end;
$$;

select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000010', true);
do $$
declare
  counter jsonb;
begin
  counter := public.write_rental_offer(
    '30000000-0000-4000-8000-000000000020', 'counter', p_offer_id => current_setting('fixture.offer')::uuid,
    p_expected_revision => 1, p_monthly_rent => '349.50', p_starts_on => '2027-01-01'
  );
  if counter->>'status' <> 'countered' or counter->>'revision' <> '2' then
    raise exception 'Counter did not advance revision';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000011', true);
do $$
declare
  accepted jsonb;
  offer uuid := current_setting('fixture.offer')::uuid;
  key uuid := '30000000-0000-4000-8000-000000000021';
begin
  begin
    perform public.write_rental_offer(key, 'accept', p_offer_id => offer, p_expected_revision => 1);
  exception when raise_exception then
    if sqlerrm <> 'Offer state or revision changed' then raise; end if;
    perform set_config('fixture.stale_rejected', 'yes', true);
  end;
  if current_setting('fixture.stale_rejected', true) is distinct from 'yes' then
    raise exception 'Stale acceptance was permitted';
  end if;
  accepted := public.write_rental_offer(key, 'accept', p_offer_id => offer, p_expected_revision => 2);
  if accepted->>'status' <> 'accepted' or accepted->>'acceptedRevision' <> '2'
     or accepted <> public.write_rental_offer(key, 'accept', p_offer_id => offer, p_expected_revision => 2) then
    raise exception 'Acceptance or retry assertion failed';
  end if;
  if (select array_agg(monthly_rent order by revision) from public.offer_revisions where offer_id = offer)
     is distinct from array[345.25,349.50]::numeric[] then
    raise exception 'Historical offer prices changed';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000010', true);
do $$
begin
  begin
    perform public.write_rental_offer(
      '30000000-0000-4000-8000-000000000022', 'accept',
      p_offer_id => current_setting('fixture.rival_offer')::uuid, p_expected_revision => 1
    );
  exception when raise_exception then
    if sqlerrm <> 'Listing no longer eligible for negotiation' then raise; end if;
    perform set_config('fixture.rival_rejected', 'yes', true);
  end;
  if current_setting('fixture.rival_rejected', true) is distinct from 'yes'
     or (select count(id) from public.rental_offers where status = 'accepted') <> 1 then
    raise exception 'More than one offer could be accepted';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user, 'public.write_rental_offer(uuid,text,uuid,uuid,integer,text,date,date,text)', 'execute')
     or has_table_privilege(current_user, 'public.offer_revisions', 'select') then
    raise exception 'Anonymous offer privilege remains enabled';
  end if;
end;
$$;

rollback;
