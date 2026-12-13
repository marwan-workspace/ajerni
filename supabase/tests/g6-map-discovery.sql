-- Disposable fixtures to verify the owner boundary and public projection.
begin;

insert into auth.users (id) values
  ('e9100000-0000-4000-8000-000000000001'), ('e9100000-0000-4000-8000-000000000002');
insert into public.profiles (id, full_name, phone_number, role, is_verified) values
  ('e9100000-0000-4000-8000-000000000001', 'Map owner', 'map-1', 'lessor', true),
  ('e9100000-0000-4000-8000-000000000002', 'Other user', 'map-2', 'tenant', false);
insert into public.properties (id, owner_id, title, city, address_line, listing_purpose,
  rental_price_monthly, sale_price, status, latitude, longitude) values
  ('e9200000-0000-4000-8000-000000000001', 'e9100000-0000-4000-8000-000000000001',
    'Nearby', 'Amman', 'Synthetic private address', 'both', 350.25, 85000, 'available', 31.960152, 35.975453),
  ('e9200000-0000-4000-8000-000000000002', 'e9100000-0000-4000-8000-000000000001',
    'Distant', 'Irbid', 'Synthetic private address', 'rent', 300, null, 'available', 32.54, 35.87),
  ('e9200000-0000-4000-8000-000000000003', 'e9100000-0000-4000-8000-000000000001',
    'Unpublished', 'Amman', 'Synthetic private address', 'rent', 350.25, null, 'draft', 31.99, 35.9);

set local role authenticated;
select set_config('request.jwt.claim.sub', 'e9100000-0000-4000-8000-000000000002', true);
do $$
begin
  begin
    perform public.set_owned_listing_discovery('e9200000-0000-4000-8000-000000000001', null, '{}', 3194, 3592);
    raise exception 'Another account changed a pin';
  exception when no_data_found then null;
  end;
  begin
    perform public.read_owned_listing_discovery('e9200000-0000-4000-8000-000000000001');
    raise exception 'Another account read owner settings';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub', 'e9100000-0000-4000-8000-000000000001', true);
do $$
declare
  listing uuid := 'e9200000-0000-4000-8000-000000000001';
begin
  if public.read_owned_listing_discovery(listing) <> '{"neighborhood":null,"amenities":[],"latitudeE2":null,"longitudeE2":null}'::jsonb then
    raise exception 'A listing must start without any location opt-in';
  end if;
  begin
    perform public.set_owned_listing_discovery(listing, null, '{}', 3195, 3592);
    raise exception 'Off-grid coordinates were accepted';
  exception when check_violation then null;
  end;
  begin
    perform public.set_owned_listing_discovery(listing, null, '{}', 3194, null);
    raise exception 'Incomplete coordinates were accepted';
  exception when check_violation then null;
  end;
  perform public.set_owned_listing_discovery(listing, ' Fixture district ', '{balcony,parking}', 3194, 3592);
  perform public.set_owned_listing_discovery('e9200000-0000-4000-8000-000000000002',
    'Fixture district', '{parking}', 3254, 3586);
  perform public.set_owned_listing_discovery('e9200000-0000-4000-8000-000000000003',
    'Fixture district', '{parking,balcony}', 3194, 3592);
end;
$$;

set local role anon;
select set_config('request.jwt.claim.sub', '', true);
do $$
declare
  listing uuid := 'e9200000-0000-4000-8000-000000000001';
  rows jsonb;
begin
  if has_column_privilege(current_user,'public.properties','address_line','select')
     or has_column_privilege(current_user,'public.properties','latitude','select')
     or has_column_privilege(current_user,'public.properties','longitude','select')
     or has_schema_privilege(current_user,'ajerni_internal','usage')
     or has_function_privilege(current_user,'public.read_owned_listing_discovery(uuid)','execute')
     or has_function_privilege(current_user,'public.set_owned_listing_discovery(uuid,text,text[],integer,integer)','execute') then
    raise exception 'Private listing data or owner operations available to guests';
  end if;
  select jsonb_agg(to_jsonb(result_row)) into rows
    from public.search_available_properties(null,null,51,null,'rent',350.25,350.25,
      'fixture DISTRICT','{parking,balcony}',3194,3592,5) as result_row;
  if jsonb_array_length(rows) is distinct from 1
     or rows->0->>'id' is distinct from listing::text
     or rows->0->>'latitude_e2' is distinct from '3194'
     or rows->0->>'longitude_e2' is distinct from '3592'
     or (rows->0) ?| array['latitude','longitude','address_line','owner_id'] then
    raise exception 'Combined filter or public projection did not match';
  end if;
  if exists (select from public.search_available_properties(null,null,51,'Irbid',null,null,null,
       'Fixture district','{parking}',3194,3592,5))
     or exists (select from public.search_available_properties(null,null,51,'Irbid',null,null,null,
       'Fixture district','{parking,balcony}',null,null,null)) then
    raise exception 'The radius or all-amenities constraint was ignored';
  end if;
  begin
    perform public.search_available_properties(null,null,51,null,null,null,null,null,null,3194,3592,null);
    raise exception 'An incomplete radius was accepted';
  exception when check_violation then null;
  end;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', 'e9100000-0000-4000-8000-000000000001', true);
do $$
declare
  listing uuid := 'e9200000-0000-4000-8000-000000000001';
begin
  perform public.set_owned_listing_discovery(listing, 'Fixture district', '{parking}', null, null);
  if not exists (select 1 from public.search_available_properties(listing,null,1,null,'sale',85000,85000,
       null,null,null,null,null) as result_row where result_row.latitude_e2 is null and result_row.longitude_e2 is null)
     or exists (select from public.search_available_properties(listing,null,1,null,null,null,null,
       null,null,3194,3592,5)) then
    raise exception 'Revoked pin remained public or sale browse regressed';
  end if;
  perform public.set_owned_listing_discovery(listing, 'Fixture district', '{parking}', 3194, 3592);
  perform public.archive_owned_property(listing);
  if exists (select from public.search_available_properties(listing,null,1,null,null,null,null,
       null,null,null,null,null)) then
    raise exception 'Archived property remained in public discovery';
  end if;
end;
$$;

-- Same neighborhood across languages, without weakening the public filter.
set local role authenticated;
select set_config('request.jwt.claim.sub', 'e9100000-0000-4000-8000-000000000001', true);
select public.set_owned_listing_discovery('e9200000-0000-4000-8000-000000000002',
  'الدَّوّار السّابع', '{parking}', 3254, 3586);
set local role anon;
select set_config('request.jwt.claim.sub', '', true);
do $$
declare
  listing uuid := 'e9200000-0000-4000-8000-000000000002';
begin
  if not exists (select from public.search_available_properties(listing,null,1,'Irbid','rent',null,300,
       ' 7th   Circle ','{parking}',null,null,null) as result_listing where result_listing.neighborhood = 'الدَّوّار السّابع')
     or not exists (select from public.search_available_properties(listing,null,1,null,'rent',null,null,
       'الدوار ٧',null,null,null,null))
     or exists (select from public.search_available_properties(listing,null,1,null,'rent',null,null,
       '8th Circle',null,null,null,null))
     or exists (select from public.search_available_properties(listing,null,1,'Amman','rent',null,null,
       'seventh circle',null,null,null,null)) then
    raise exception 'Neighborhood matching altered names, weakened filters or missed an alias';
  end if;
end;
$$;

rollback;
