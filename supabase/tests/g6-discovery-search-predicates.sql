-- Verify FR-10 / AI-05 bedroom, bathroom, area_sqm, and property_type search
-- predicates, owner-only spec writes, and strict input validation.
begin;

insert into auth.users (id, email) values
  ('ee600000-0000-4000-8000-000000000001', 'owner-specs@example.test'),
  ('ee600000-0000-4000-8000-000000000002', 'outsider-specs@example.test');

insert into public.profiles (id, full_name, role) values
  ('ee600000-0000-4000-8000-000000000001', 'Specs Owner', 'lessor'),
  ('ee600000-0000-4000-8000-000000000002', 'Specs Outsider', 'tenant');

insert into public.properties (
  id, owner_id, title, description, city, address_line,
  listing_purpose, status, rental_price_monthly
) values
  (
    'ee600000-0000-4000-8000-000000000011',
    'ee600000-0000-4000-8000-000000000001',
    'Khalda 3BR Apartment', 'Spacious apartment', 'Amman', 'Private St 1',
    'rent', 'available', 420.000
  ),
  (
    'ee600000-0000-4000-8000-000000000012',
    'ee600000-0000-4000-8000-000000000001',
    'Sweifieh Studio', 'Compact studio', 'Amman', 'Private St 2',
    'rent', 'available', 240.000
  ),
  (
    'ee600000-0000-4000-8000-000000000013',
    'ee600000-0000-4000-8000-000000000001',
    'Hidden Draft Villa', 'Draft only', 'Amman', 'Private St 3',
    'rent', 'draft', 900.000
  );

-- 1. Owner can set specs; outsider is denied
set local role authenticated;
select set_config('request.jwt.claim.sub', 'ee600000-0000-4000-8000-000000000001', true);
select public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 3::smallint, 2::smallint, 145, 'apartment');
select public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000012', 0::smallint, 1::smallint, 48, 'studio');
select public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000013', 5::smallint, 4::smallint, 380, 'villa');

select set_config('request.jwt.claim.sub', 'ee600000-0000-4000-8000-000000000002', true);
do $$
begin
  begin
    perform public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 1::smallint, 1::smallint, 50, 'studio');
    raise exception 'Expected outsider spec update to fail';
  exception when no_data_found then
    null;
  end;
end;
$$;

-- 2. Anon cannot execute set_owned_listing_specs, can query search_listing_cards_v2
set local role anon;
select set_config('request.jwt.claim.sub', '', true);

do $$
declare
  v_count integer;
begin
  if has_function_privilege(current_user, 'public.set_owned_listing_specs(uuid,smallint,smallint,integer,text)', 'execute') then
    raise exception 'anon must not execute set_owned_listing_specs';
  end if;

  -- Filter by min_bedrooms = 3 -> matches only apartment (draft villa excluded)
  select count(*) into v_count
  from public.search_listing_cards_v2(
    null, null, 20, 'Amman', 'rent', null, null, null, null, null, null, null,
    3::smallint, null, null, null, null
  )
  where id in (
    'ee600000-0000-4000-8000-000000000011',
    'ee600000-0000-4000-8000-000000000012',
    'ee600000-0000-4000-8000-000000000013'
  );
  if v_count <> 1 then
    raise exception 'Expected 1 match for min_bedrooms=3, got %', v_count;
  end if;

  -- Filter by property_type = studio + max_area_sqm = 60 -> matches only studio
  select count(*) into v_count
  from public.search_listing_cards_v2(
    null, null, 20, 'Amman', 'rent', null, null, null, null, null, null, null,
    null, null, null, 60, 'studio'
  )
  where id in (
    'ee600000-0000-4000-8000-000000000011',
    'ee600000-0000-4000-8000-000000000012'
  );
  if v_count <> 1 then
    raise exception 'Expected 1 match for studio <= 60 sqm, got %', v_count;
  end if;

  -- Filter by min_bathrooms = 2 & min_area_sqm = 120 -> matches only apartment
  select count(*) into v_count
  from public.search_listing_cards_v2(
    null, null, 20, 'Amman', 'rent', null, null, null, null, null, null, null,
    null, 2::smallint, 120, 200, 'apartment'
  )
  where id = 'ee600000-0000-4000-8000-000000000011';
  if v_count <> 1 then
    raise exception 'Expected apartment to match combined specs';
  end if;

  -- Inverted area range rejected with 23514
  begin
    perform public.search_listing_cards_v2(
      null, null, 20, null, null, null, null, null, null, null, null, null,
      null, null, 200, 100, null
    );
    raise exception 'Expected inverted area bounds to fail';
  exception when check_violation then
    null;
  end;

  -- Invalid property_type rejected with 23514
  begin
    perform public.search_listing_cards_v2(
      null, null, 20, null, null, null, null, null, null, null, null, null,
      null, null, null, null, 'castle'
    );
    raise exception 'Expected invalid property_type to fail';
  exception when check_violation then
    null;
  end;
end;
$$;

rollback;
