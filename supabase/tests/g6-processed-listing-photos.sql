-- Disposable fixture. The SQL test uses synthetic WebP headers while the
-- connected and unit tests exercise actual image decoding and re-encoding.
begin;

insert into auth.users (id) values
  ('e7100000-0000-4000-8000-000000000001'), ('e7100000-0000-4000-8000-000000000002');
insert into public.profiles (id, full_name, phone_number, role, is_verified) values
  ('e7100000-0000-4000-8000-000000000001', 'Gallery owner', 'gallery-fixture-1', 'lessor', true),
  ('e7100000-0000-4000-8000-000000000002', 'Gallery outsider', 'gallery-fixture-2', 'lessor', true);
insert into public.properties (id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values ('e7200000-0000-4000-8000-000000000001', 'e7100000-0000-4000-8000-000000000001',
  'Private gallery draft', 'Amman', 'Synthetic address', 'rent', 350, 'draft');

set local role authenticated;
select set_config('request.jwt.claim.sub','e7100000-0000-4000-8000-000000000001',true);
select set_config('fixture.storage_operation','object.upload',true);
do $$
declare
  listing uuid := 'e7200000-0000-4000-8000-000000000001';
  first_id uuid := public.reserve_listing_photo(listing, gen_random_uuid(), 'image/png');
  second_id uuid := public.reserve_listing_photo(listing, gen_random_uuid(), 'image/png');
begin
  perform set_config('fixture.gallery_first',first_id::text,true);
  perform set_config('fixture.gallery_second',second_id::text,true);
  insert into storage.objects(bucket_id,name) values
    ('listing-photo-quarantine', public.listing_photo_receipt(listing, first_id)->>'objectPath'),
    ('listing-photo-quarantine', public.listing_photo_receipt(listing, second_id)->>'objectPath');
  if has_function_privilege('authenticated', 'public.finish_listing_photo(uuid,uuid,uuid,text)', 'execute')
     or has_function_privilege('authenticated', 'public.close_stale_listing_photo_uploads()', 'execute')
     or has_schema_privilege('authenticated','ajerni_internal','usage') then
    raise exception 'Client can write encoded bytes, run cleanup or see the photo table';
  end if;
end;
$$;

set local role service_role;
do $$
declare
  owner_id uuid := 'e7100000-0000-4000-8000-000000000001';
  listing uuid := 'e7200000-0000-4000-8000-000000000001';
  first_id uuid := current_setting('fixture.gallery_first')::uuid;
  second_id uuid := current_setting('fixture.gallery_second')::uuid;
  payload text := encode(decode('524946460400000057454250','hex'),'base64');
  saved jsonb;
begin
  saved := public.finish_listing_photo(owner_id, listing, first_id, payload);
  if saved->>'id' is distinct from first_id::text
     or public.finish_listing_photo(owner_id, listing, first_id, payload) is distinct from saved then
    raise exception 'Photo finalization is not stable under retry';
  end if;
  perform public.finish_listing_photo(owner_id, listing, second_id, payload);
  if (select count(*) from public.close_stale_listing_photo_uploads()) <> 2 then
    raise exception 'Cleanup did not select both closed raw objects';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','e7100000-0000-4000-8000-000000000002',true);
do $$
declare
  listing uuid := 'e7200000-0000-4000-8000-000000000001';
  photo uuid := current_setting('fixture.gallery_first')::uuid;
begin
  if public.read_listing_photo(listing, photo, true) is not null
     or public.read_listing_photo(listing, photo, false) is not null then
    raise exception 'Outsider accessed a draft image';
  end if;
  begin
    perform public.set_listing_photo_caption(listing, photo, 'Foreign edit');
    raise exception 'Outsider edited a photo' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','e7100000-0000-4000-8000-000000000001',true);
do $$
declare
  listing uuid := 'e7200000-0000-4000-8000-000000000001';
  first_id uuid := current_setting('fixture.gallery_first')::uuid;
  second_id uuid := current_setting('fixture.gallery_second')::uuid;
begin
  if exists (select 1 from public.search_listing_cards(listing,null,1,null,null,null,null,null,null,null,null,null)) then
    raise exception 'Search disclosed a private draft cover';
  end if;
  if public.read_listing_photo(listing, first_id, true) is null
     or (select count(*) from public.list_listing_photos(listing, false)) <> 0 then
    raise exception 'Private draft preview or public denial failed';
  end if;
  begin
    perform public.order_listing_photos(listing, array[first_id, first_id]);
    raise exception 'Duplicate photo order was accepted' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  perform public.order_listing_photos(listing, array[second_id, first_id]);
  perform public.set_listing_photo_caption(listing, second_id, ' Kitchen ');
  if not exists (select 1 from public.list_listing_photos(listing, true)
    where id = second_id and "position" = 1 and caption = 'Kitchen') then
    raise exception 'Caption or cover change failed';
  end if;
  perform public.publish_property(listing);
end;
$$;

set local role anon;
select set_config('request.jwt.claim.sub','',true);
do $$
declare
  listing uuid := 'e7200000-0000-4000-8000-000000000001';
  photo uuid := current_setting('fixture.gallery_second')::uuid;
begin
  if (select cover_photo_id from public.search_listing_cards(listing,null,1,null,null,null,null,null,null,null,null,null)) is distinct from photo then
    raise exception 'Public cover did not match the owner-selected photo';
  end if;
  if public.read_listing_photo(listing, photo, false) is null
     or public.read_listing_photo(listing, photo, true) is not null then
    raise exception 'Published image visibility failed';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','e7100000-0000-4000-8000-000000000001',true);
do $$
declare
  listing uuid := 'e7200000-0000-4000-8000-000000000001';
  first_id uuid := current_setting('fixture.gallery_first')::uuid;
  second_id uuid := current_setting('fixture.gallery_second')::uuid;
begin
  perform public.delete_listing_photo(listing, second_id);
  perform public.delete_listing_photo(listing, second_id);
  if public.read_listing_photo(listing, second_id, false) is not null
     or not exists (select 1 from public.list_listing_photos(listing, true) where id = first_id and "position" = 1) then
    raise exception 'Deleting the cover did not remove it and promote the next photo';
  end if;
  if (select cover_photo_id from public.search_listing_cards(listing,null,1,null,null,null,null,null,null,null,null,null)) is distinct from first_id then
    raise exception 'Search retained the deleted cover';
  end if;
  perform public.archive_owned_property(listing);
  if exists (select 1 from public.search_listing_cards(listing,null,1,null,null,null,null,null,null,null,null,null)) then
    raise exception 'Archived cover still visible';
  end if;
  if public.read_listing_photo(listing, first_id, false) is not null
     or public.read_listing_photo(listing, first_id, true) is null then
    raise exception 'Archiving did not revoke public bytes while preserving owner access';
  end if;
end;
$$;

rollback;
