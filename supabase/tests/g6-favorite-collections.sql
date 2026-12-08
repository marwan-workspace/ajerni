-- Disposable synthetic data only.
begin;

insert into auth.users (id) values
  ('e8100000-0000-4000-8000-000000000001'), ('e8100000-0000-4000-8000-000000000002');
insert into public.profiles (id, full_name, phone_number, role, is_verified) values
  ('e8100000-0000-4000-8000-000000000001', 'Collection owner', 'collections-1', 'tenant', false),
  ('e8100000-0000-4000-8000-000000000002', 'Listing owner', 'collections-2', 'lessor', true);
insert into public.properties (id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
  values ('e8200000-0000-4000-8000-000000000001', 'e8100000-0000-4000-8000-000000000002',
    'Fixture listing', 'Amman', 'Synthetic address', 'rent', 350, 'available');

set local role authenticated;
select set_config('request.jwt.claim.sub', 'e8100000-0000-4000-8000-000000000001', true);
do $$
declare
  collection uuid := 'e8300000-0000-4000-8000-000000000001';
  listing uuid := 'e8200000-0000-4000-8000-000000000001';
begin
  if has_function_privilege('anon', 'public.list_favorite_collections(uuid)', 'execute') then
    raise exception 'Anonymous collections access';
  end if;
  perform public.save_favorite_collection(collection, '  Shortlist  ');
  perform public.save_favorite_collection(collection, 'Shortlist');
  begin
    perform public.save_favorite_collection(gen_random_uuid(), 'SHORTLIST');
    raise exception 'Duplicate name allowed' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.set_favorite_collection_item(collection, listing, true);
    raise exception 'A non-favorite was accepted' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  perform public.save_property_favorite(listing);
  perform public.set_favorite_collection_item(collection, listing, true);
  perform public.set_favorite_collection_item(collection, listing, true);
  if not exists (select 1 from public.list_favorite_collections(listing)
    where id = collection and name = 'Shortlist' and listing_count = 1 and contains_listing)
    or (select count(*) from public.read_favorite_collection(collection, null, 10)) <> 1 then
    raise exception 'Membership or retry did not round-trip';
  end if;
  perform public.remove_property_favorite(listing);
  perform public.save_property_favorite(listing);
  if exists (select 1 from public.read_favorite_collection(collection, null, 10)) then
    raise exception 'A global unfavorite left behind collection membership';
  end if;
  perform public.set_favorite_collection_item(collection, listing, true);
end;
$$;

select set_config('request.jwt.claim.sub', 'e8100000-0000-4000-8000-000000000002', true);
do $$
declare
  collection uuid := 'e8300000-0000-4000-8000-000000000001';
  listing uuid := 'e8200000-0000-4000-8000-000000000001';
begin
  if exists (select 1 from public.list_favorite_collections(listing)) then raise exception 'Other collections visible'; end if;
  begin
    perform public.read_favorite_collection(collection, null, 10);
    raise exception 'Other collection contents visible' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.set_favorite_collection_item(collection, listing, false);
    raise exception 'Other membership modified' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  perform public.delete_favorite_collection(collection);
  perform public.archive_owned_property(listing);
end;
$$;

select set_config('request.jwt.claim.sub', 'e8100000-0000-4000-8000-000000000001', true);
do $$
declare
  collection uuid := 'e8300000-0000-4000-8000-000000000001';
  listing uuid := 'e8200000-0000-4000-8000-000000000001';
begin
  if exists (select 1 from public.read_favorite_collection(collection, null, 10))
     or not exists (select 1 from public.list_favorite_collections(listing) where id = collection and listing_count = 0) then
    raise exception 'Archived listing did not disappear or collection was removed by outsider';
  end if;
  perform public.remove_property_favorite(listing);
  perform public.delete_favorite_collection(collection);
  perform public.delete_favorite_collection(collection);
  if exists (select 1 from public.list_favorite_collections(null)) then raise exception 'Collection was not deleted'; end if;
end;
$$;

rollback;
