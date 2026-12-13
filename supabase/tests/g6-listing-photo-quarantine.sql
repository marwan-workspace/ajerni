-- Disposable fixture. Storage metadata here never contains file bytes.
begin;

create policy fixture_broad_photo_objects on storage.objects for all to public using (true) with check (true);
create policy fixture_broad_photo_buckets on storage.buckets for all to public using (true) with check (true);
insert into storage.buckets (id, name) values ('ordinary-photo-fixture', 'ordinary-photo-fixture');

insert into auth.users (id) values
  ('e6100000-0000-4000-8000-000000000001'), ('e6100000-0000-4000-8000-000000000002');
insert into public.profiles (id, full_name, phone_number, role) values
  ('e6100000-0000-4000-8000-000000000001', 'Photo owner', 'photo-fixture-owner', 'lessor'),
  ('e6100000-0000-4000-8000-000000000002', 'Photo outsider', 'photo-fixture-other', 'lessor');
insert into public.properties (id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values
  ('e6200000-0000-4000-8000-000000000001', 'e6100000-0000-4000-8000-000000000001',
    'Photo draft', 'Amman', 'Synthetic address', 'rent', 350, 'draft'),
  ('e6200000-0000-4000-8000-000000000002', 'e6100000-0000-4000-8000-000000000001',
    'Photo listing', 'Amman', 'Synthetic address', 'rent', 350, 'available');

do $$
begin
  if not exists (select 1 from storage.buckets where id = 'listing-photo-quarantine' and not public
    and file_size_limit = 5242880 and allowed_mime_types = array['image/jpeg', 'image/png']) then
    raise exception 'Private photo bucket constraints are missing';
  end if;
  if has_function_privilege('anon', 'public.reserve_listing_photo(uuid,uuid,text)', 'execute')
     or has_function_privilege('anon', 'public.listing_photo_receipt(uuid,uuid)', 'execute')
     or has_table_privilege('authenticated', 'public.listing_photo_uploads', 'select') then
    raise exception 'Photo reservations have broad database grants';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','e6100000-0000-4000-8000-000000000001',true);

do $$
declare
  listing uuid := 'e6200000-0000-4000-8000-000000000001';
  other_listing uuid := 'e6200000-0000-4000-8000-000000000002';
  request_key uuid := 'e6300000-0000-4000-8000-000000000001';
  upload uuid := public.reserve_listing_photo(listing, request_key, 'image/jpeg');
  receipt jsonb := public.listing_photo_receipt(listing, upload);
begin
  if receipt->>'status' is distinct from 'reserved'
     or receipt->>'objectPath' is distinct from (listing || '/' || upload || '.jpg')
     or upload is distinct from public.reserve_listing_photo(listing, request_key, 'image/jpeg') then
    raise exception 'Photo receipt or exact retry changed';
  end if;
  begin
    perform public.reserve_listing_photo(other_listing, request_key, 'image/jpeg');
    raise exception 'Photo request key was reused for another listing' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.reserve_listing_photo(listing, request_key, 'image/png');
    raise exception 'Photo request key was reused for another type' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.reserve_listing_photo(listing, gen_random_uuid(), 'image/svg+xml');
    raise exception 'Unsupported image reservation succeeded' using errcode = 'XX000';
  exception when check_violation then null;
  end;
  perform set_config('fixture.photo_id',upload::text,true);
  perform set_config('fixture.photo_path',receipt->>'objectPath',true);
end;
$$;

select set_config('fixture.storage_operation','object.sign_upload_url',true);
do $$
begin
  begin
    insert into storage.objects (bucket_id, name) values ('listing-photo-quarantine', current_setting('fixture.photo_path'));
    raise exception 'Signed upload was accepted' using errcode = 'XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','e6100000-0000-4000-8000-000000000002',true);
select set_config('fixture.storage_operation','object.upload',true);
do $$
declare
  listing uuid := 'e6200000-0000-4000-8000-000000000001';
begin
  if public.listing_photo_receipt(listing, current_setting('fixture.photo_id')::uuid) is not null then
    raise exception 'An outsider could read the photo receipt';
  end if;
  begin
    perform public.reserve_listing_photo(listing, gen_random_uuid(), 'image/jpeg');
    raise exception 'An outsider reserved a photo' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  begin
    insert into storage.objects (bucket_id, name) values ('listing-photo-quarantine', current_setting('fixture.photo_path'));
    raise exception 'An outsider used the reserved object path' using errcode = 'XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','e6100000-0000-4000-8000-000000000001',true);
do $$
declare
  listing uuid := 'e6200000-0000-4000-8000-000000000001';
  upload uuid := current_setting('fixture.photo_id')::uuid;
  object_path text := current_setting('fixture.photo_path');
  last_upload uuid;
begin
  insert into storage.objects (bucket_id, name) values ('listing-photo-quarantine', object_path);
  insert into storage.objects (bucket_id, name) values ('ordinary-photo-fixture', 'other-bucket.png');
  if public.listing_photo_receipt(listing, upload)->>'status' is distinct from 'quarantined'
     or not exists (select 1 from storage.objects where bucket_id = 'ordinary-photo-fixture')
     or exists (select 1 from storage.objects where bucket_id = 'listing-photo-quarantine')
     or exists (select 1 from storage.buckets where id = 'listing-photo-quarantine') then
    raise exception 'Quarantine or unrelated bucket visibility changed';
  end if;
  update storage.objects set name = 'overwrite' where bucket_id = 'listing-photo-quarantine';
  if found then raise exception 'The owner could overwrite quarantined data'; end if;
  delete from storage.objects where bucket_id = 'listing-photo-quarantine';
  if found then raise exception 'The owner could delete quarantined data'; end if;

  for slot in 2..8 loop
    last_upload := public.reserve_listing_photo(listing, gen_random_uuid(), 'image/png');
  end loop;
  begin
    perform public.reserve_listing_photo(listing, gen_random_uuid(), 'image/png');
    raise exception 'The per-listing slot cap was bypassed' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  perform set_config('fixture.expired_photo_id',last_upload::text,true);
  perform set_config('fixture.expired_photo_path',public.listing_photo_receipt(listing, last_upload)->>'objectPath',true);
end;
$$;

reset role;
update public.listing_photo_uploads set expires_at = clock_timestamp() - interval '1 minute'
  where id in (current_setting('fixture.photo_id')::uuid, current_setting('fixture.expired_photo_id')::uuid);

set local role authenticated;
do $$
declare
  listing uuid := 'e6200000-0000-4000-8000-000000000001';
  old_upload uuid := current_setting('fixture.expired_photo_id')::uuid;
  fresh_upload uuid;
  fresh_path text;
begin
  if public.listing_photo_receipt(listing, old_upload)->>'status' is distinct from 'expired' then
    raise exception 'Expired receipt still allows upload';
  end if;
  begin
    insert into storage.objects (bucket_id, name)
      values ('listing-photo-quarantine', current_setting('fixture.expired_photo_path'));
    raise exception 'Expired upload succeeded' using errcode = 'XX000';
  exception when insufficient_privilege then null;
  end;
  fresh_upload := public.reserve_listing_photo(listing, gen_random_uuid(), 'image/png');
  fresh_path := public.listing_photo_receipt(listing, fresh_upload)->>'objectPath';
  if fresh_upload is null or public.listing_photo_receipt(listing, old_upload) is not null
     or public.listing_photo_receipt(listing, current_setting('fixture.photo_id')::uuid)->>'status' is distinct from 'quarantined' then
    raise exception 'Reclaiming an unused slot discarded a stored photo or reused the path';
  end if;

  perform public.archive_owned_property(listing);
  if public.listing_photo_receipt(listing, fresh_upload)->>'status' is distinct from 'closed' then
    raise exception 'Archive left a new photo receipt open';
  end if;
  begin
    insert into storage.objects (bucket_id, name) values ('listing-photo-quarantine', fresh_path);
    raise exception 'An archived listing accepted photo data' using errcode = 'XX000';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.reserve_listing_photo(listing, gen_random_uuid(), 'image/png');
    raise exception 'An archived listing accepted a new reservation' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
end;
$$;

rollback;
