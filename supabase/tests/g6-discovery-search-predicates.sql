-- Verify FR-10 / AI-05 bedroom, bathroom, area_sqm, and property_type search
-- predicates, owner-only spec reads/writes, null preservation, invalid value
-- rejection, editing existing listings, and persistence into public search.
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
  ),
  (
    'ee600000-0000-4000-8000-000000000014',
    'ee600000-0000-4000-8000-000000000001',
    'Legacy Null Specs Flat', 'No specs row', 'Amman', 'Private St 4',
    'rent', 'available', 310.000
  );

-- 1. Owner reads all-null specs on legacy listing, saves specs, edits specs, and rejects invalid values
set local role authenticated;
select set_config('request.jwt.claim.sub', 'ee600000-0000-4000-8000-000000000001', true);

do $$
declare
  v_specs jsonb;
begin
  v_specs := public.read_owned_listing_specs('ee600000-0000-4000-8000-000000000014');
  if v_specs <> '{"bedrooms":null,"bathrooms":null,"areaSqm":null,"propertyType":null}'::jsonb then
    raise exception 'Expected all-null legacy specs, got %', v_specs;
  end if;

  -- Invalid values rejected with 23514
  begin
    perform public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', -1::smallint, 2::smallint, 140, 'apartment');
    raise exception 'Expected negative bedrooms to fail';
  exception when check_violation then null;
  end;

  begin
    perform public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 2::smallint, 1::smallint, 5, 'apartment');
    raise exception 'Expected areaSqm < 10 to fail';
  exception when check_violation then null;
  end;

  begin
    perform public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 2::smallint, 1::smallint, 120, 'castle');
    raise exception 'Expected invalid propertyType to fail';
  exception when check_violation then null;
  end;
end;
$$;

-- Seed neighborhood & amenities before specs to prove specs preserve discovery metadata
select public.set_owned_listing_discovery('ee600000-0000-4000-8000-000000000011', 'Khalda', '{parking}', 3198, 3586);
select public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 3::smallint, 2::smallint, 145, 'apartment');
select public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000012', 0::smallint, 1::smallint, 48, 'studio');
select public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000013', 5::smallint, 4::smallint, 380, 'villa');

-- Verify owner read matches saved specs, preserves discovery metadata, edits specs, and supports clearing to null
do $$
declare
  v_specs jsonb;
  v_disc jsonb;
begin
  v_specs := public.read_owned_listing_specs('ee600000-0000-4000-8000-000000000011');
  if v_specs <> '{"bedrooms":3,"bathrooms":2,"areaSqm":145,"propertyType":"apartment"}'::jsonb then
    raise exception 'Unexpected saved specs: %', v_specs;
  end if;

  v_disc := public.read_owned_listing_discovery('ee600000-0000-4000-8000-000000000011');
  if v_disc->>'neighborhood' <> 'Khalda' then
    raise exception 'set_owned_listing_specs must preserve neighborhood, got %', v_disc;
  end if;

  -- Clear bathrooms to null and update bedrooms/area/type, then restore bathrooms=2
  perform public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 4::smallint, null, 160, 'duplex');
  v_specs := public.read_owned_listing_specs('ee600000-0000-4000-8000-000000000011');
  if v_specs <> '{"bedrooms":4,"bathrooms":null,"areaSqm":160,"propertyType":"duplex"}'::jsonb then
    raise exception 'Unexpected null-cleared specs: %', v_specs;
  end if;

  perform public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 4::smallint, 2::smallint, 160, 'duplex');
  v_specs := public.read_owned_listing_specs('ee600000-0000-4000-8000-000000000011');
  if v_specs <> '{"bedrooms":4,"bathrooms":2,"areaSqm":160,"propertyType":"duplex"}'::jsonb then
    raise exception 'Unexpected updated specs: %', v_specs;
  end if;
end;
$$;

-- 2. Unrelated user denied both read_owned_listing_specs and set_owned_listing_specs
select set_config('request.jwt.claim.sub', 'ee600000-0000-4000-8000-000000000002', true);
do $$
begin
  begin
    perform public.read_owned_listing_specs('ee600000-0000-4000-8000-000000000011');
    raise exception 'Expected outsider spec read to fail';
  exception when no_data_found then null;
  end;

  begin
    perform public.set_owned_listing_specs('ee600000-0000-4000-8000-000000000011', 1::smallint, 1::smallint, 50, 'studio');
    raise exception 'Expected outsider spec update to fail';
  exception when no_data_found then null;
  end;
end;
$$;

-- 3. Anon cannot execute owner spec RPCs; public search reflects persisted edits and preserves legacy null-spec listings
set local role anon;
select set_config('request.jwt.claim.sub', '', true);

do $$
declare
  v_count integer;
  v_row record;
begin
  if has_function_privilege(current_user, 'public.set_owned_listing_specs(uuid,smallint,smallint,integer,text)', 'execute')
     or has_function_privilege(current_user, 'public.read_owned_listing_specs(uuid)', 'execute') then
    raise exception 'anon must not execute owner spec RPCs';
  end if;

  -- Legacy null-spec listing still appears in unfiltered public search with null specs
  select bedrooms, bathrooms, area_sqm, property_type into v_row
  from public.search_listing_cards_v2(
    'ee600000-0000-4000-8000-000000000014', null, 1, null, null, null, null, null, null, null, null, null
  );
  if v_row.bedrooms is not null or v_row.bathrooms is not null or v_row.area_sqm is not null or v_row.property_type is not null then
    raise exception 'Legacy null specs should stay null in public search';
  end if;

  -- Edited listing matches updated duplex / 4 bedrooms / 160 sqm in public search (draft excluded)
  select count(*) into v_count
  from public.search_listing_cards_v2(
    null, null, 20, 'Amman', 'rent', null, null, null, null, null, null, null,
    4::smallint, 2::smallint, 150, 200, 'duplex'
  )
  where id in (
    'ee600000-0000-4000-8000-000000000011',
    'ee600000-0000-4000-8000-000000000012',
    'ee600000-0000-4000-8000-000000000013',
    'ee600000-0000-4000-8000-000000000014'
  );
  if v_count <> 1 then
    raise exception 'Expected 1 match for edited 4BR duplex, got %', v_count;
  end if;

  -- Studio filter still matches studio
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

  -- Inverted area range rejected with 23514
  begin
    perform public.search_listing_cards_v2(
      null, null, 20, null, null, null, null, null, null, null, null, null,
      null, null, 200, 100, null
    );
    raise exception 'Expected inverted area bounds to fail';
  exception when check_violation then null;
  end;

  -- Invalid property_type rejected with 23514
  begin
    perform public.search_listing_cards_v2(
      null, null, 20, null, null, null, null, null, null, null, null, null,
      null, null, null, null, 'castle'
    );
    raise exception 'Expected invalid property_type to fail';
  exception when check_violation then null;
  end;
end;
$$;

rollback;
