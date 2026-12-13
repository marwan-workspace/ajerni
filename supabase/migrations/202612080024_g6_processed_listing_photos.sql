begin;

alter table public.listing_photo_uploads add column closed_at timestamptz;

-- Store only the bounded, re-encoded WebP. Keeping the artifact in this row
-- makes publication, ordering and withdrawal atomic with its metadata.
create table ajerni_internal.listing_photos (
  id uuid primary key references public.listing_photo_uploads(id) on delete restrict,
  property_id uuid not null references public.properties(id) on delete restrict,
  position smallint not null check (position between 1 and 8),
  caption text not null default '' check (char_length(caption) <= 140),
  image_bytes bytea not null check (octet_length(image_bytes) between 12 and 524288
    and substring(image_bytes from 1 for 4) = decode('52494646', 'hex')
    and substring(image_bytes from 9 for 4) = decode('57454250', 'hex')),
  unique (property_id, position) deferrable initially deferred
);
revoke all on ajerni_internal.listing_photos from public, anon, authenticated;

create or replace function ajerni_internal.can_upload_listing_photo(p_path text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  listing_id uuid;
begin
  if actor is null or storage.allow_only_operation('object.upload') is not true then return false; end if;
  select property_id into listing_id from public.listing_photo_uploads
    where object_path = p_path and owner_id = actor;
  if not found then return false; end if;
  perform 1 from public.properties
    where id = listing_id and owner_id = actor and status in ('draft', 'available') for share;
  if not found then return false; end if;
  perform 1 from public.listing_photo_uploads where property_id = listing_id and owner_id = actor
    and object_path = p_path and closed_at is null and expires_at > clock_timestamp() for share;
  return found;
end;
$$;

create or replace function public.reserve_listing_photo(p_property_id uuid, p_request_id uuid, p_content_type text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  listing_status public.property_status;
  upload public.listing_photo_uploads%rowtype;
  free_slot smallint;
begin
  if p_request_id is null or p_content_type is null or p_content_type not in ('image/jpeg', 'image/png') then
    raise exception 'Invalid image reservation' using errcode = '23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('listing-photo:' || actor::text || ':' || p_request_id::text, 0));
  select status into listing_status from public.properties
    where id = p_property_id and owner_id = actor for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;

  select * into upload from public.listing_photo_uploads where owner_id = actor and request_id = p_request_id;
  if found then
    if upload.property_id <> p_property_id or upload.content_type <> p_content_type then
      raise exception 'Request key already used';
    end if;
    if listing_status in ('draft', 'available') and upload.closed_at is null
       and upload.expires_at <= clock_timestamp() and not exists (
         select 1 from storage.objects where bucket_id = 'listing-photo-quarantine' and name = upload.object_path
       ) then
      update public.listing_photo_uploads set expires_at = clock_timestamp() + interval '15 minutes' where id = upload.id;
    end if;
    return upload.id;
  end if;
  if listing_status not in ('draft', 'available') then raise exception 'Listing is closed to photo uploads'; end if;

  delete from public.listing_photo_uploads old
    where old.property_id = p_property_id and (old.closed_at is not null or old.expires_at <= clock_timestamp())
      and not exists (select 1 from ajerni_internal.listing_photos photo where photo.id = old.id)
      and not exists (select 1 from storage.objects where bucket_id = 'listing-photo-quarantine' and name = old.object_path);

  select min(candidate)::smallint into free_slot from generate_series(1, 8) as slots(candidate)
    where not exists (select 1 from public.listing_photo_uploads u
      where u.property_id = p_property_id and u.slot = candidate);
  if free_slot is null then raise exception 'Listing photo slot limit reached'; end if;

  insert into public.listing_photo_uploads (property_id, owner_id, request_id, slot, content_type, expires_at)
  values (p_property_id, actor, p_request_id, free_slot, p_content_type, clock_timestamp() + interval '15 minutes')
  returning id into upload.id;
  return upload.id;
end;
$$;

create or replace function public.listing_photo_receipt(p_property_id uuid, p_upload_id uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', upload.id, 'propertyId', upload.property_id, 'bucket', 'listing-photo-quarantine',
    'objectPath', upload.object_path, 'contentType', upload.content_type, 'expiresAt', upload.expires_at,
    'status', case
      when upload.closed_at is not null then 'closed'
      when exists (select 1 from storage.objects
        where bucket_id = 'listing-photo-quarantine' and name = upload.object_path) then 'quarantined'
      when p.status not in ('draft', 'available') then 'closed'
      when upload.expires_at <= statement_timestamp() then 'expired'
      else 'reserved'
    end
  )
  from public.listing_photo_uploads upload join public.properties p on p.id = upload.property_id
  where upload.id = p_upload_id and p.id = p_property_id
    and p.owner_id = (select auth.uid()) and p.owner_id = upload.owner_id
$$;

-- The NestJS processor is the only caller that can commit transformed bytes.
-- NULL closes a rejected upload with no public artifact. A retry returns the
-- existing committed photo without overwriting it.
create function public.finish_listing_photo(p_actor uuid, p_property_id uuid, p_photo_id uuid, p_webp text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  listing_status public.property_status;
  upload public.listing_photo_uploads%rowtype;
  photo ajerni_internal.listing_photos%rowtype;
begin
  select status into listing_status from public.properties
    where id = p_property_id and owner_id = p_actor for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  select * into upload from public.listing_photo_uploads
    where id = p_photo_id and property_id = p_property_id and owner_id = p_actor for update;
  if not found then raise exception 'Photo upload not found' using errcode = 'P0002'; end if;
  select * into photo from ajerni_internal.listing_photos where id = p_photo_id;
  if found then
    return jsonb_build_object('id', photo.id, 'caption', photo.caption, 'position', photo.position);
  end if;
  if upload.closed_at is not null or listing_status not in ('draft', 'available')
     or upload.expires_at + interval '24 hours' <= clock_timestamp() then
    raise exception 'Photo upload closed';
  end if;
  if not exists (select 1 from storage.objects
    where bucket_id = 'listing-photo-quarantine' and name = upload.object_path) then
    raise exception 'Photo bytes have not arrived';
  end if;
  update public.listing_photo_uploads set closed_at = clock_timestamp() where id = p_photo_id;
  if p_webp is null then return null; end if;
  if char_length(p_webp) > 699052 then raise exception 'Processed image is too large' using errcode = '23514'; end if;
  insert into ajerni_internal.listing_photos (id, property_id, position, image_bytes)
  select p_photo_id, p_property_id, (coalesce(max(position), 0) + 1)::smallint, decode(p_webp, 'base64')
    from ajerni_internal.listing_photos where property_id = p_property_id
  returning * into photo;
  return jsonb_build_object('id', photo.id, 'caption', photo.caption, 'position', photo.position);
end;
$$;

create function public.list_listing_photos(p_property_id uuid, p_owner_view boolean)
returns table (id uuid, "position" smallint, caption text)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_owner_view is true and not exists (
    select 1 from public.properties listing where listing.id = p_property_id and listing.owner_id = auth.uid()
  ) then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  return query select photo.id, photo.position, photo.caption from ajerni_internal.listing_photos photo
    join public.properties p on p.id = photo.property_id
    where p.id = p_property_id and (p.status = 'available' or (p_owner_view is true and p.owner_id = auth.uid()))
    order by photo.position;
end;
$$;

create function public.read_listing_photo(p_property_id uuid, p_photo_id uuid, p_owner_view boolean)
returns text language sql stable security definer set search_path = ''
as $$
  select encode(photo.image_bytes, 'base64') from ajerni_internal.listing_photos photo
    join public.properties p on p.id = photo.property_id
    where p.id = p_property_id and photo.id = p_photo_id
      and (case when p_owner_view is true then p.owner_id = auth.uid() else p.status = 'available' end)
$$;

create function public.set_listing_photo_caption(p_property_id uuid, p_photo_id uuid, p_caption text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if p_caption is null or char_length(btrim(p_caption)) > 140 then
    raise exception 'Invalid photo caption' using errcode = '23514';
  end if;
  perform 1 from public.properties where id = p_property_id and owner_id = auth.uid() for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  update ajerni_internal.listing_photos set caption = btrim(p_caption) where property_id = p_property_id and id = p_photo_id;
  if not found then raise exception 'Photo not found' using errcode = 'P0002'; end if;
end;
$$;

create function public.order_listing_photos(p_property_id uuid, p_ids uuid[])
returns void language plpgsql security definer set search_path = ''
as $$
begin
  perform 1 from public.properties where id = p_property_id and owner_id = auth.uid() for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  if cardinality(p_ids) is null or cardinality(p_ids) > 8
     or cardinality(p_ids) <> (select count(*) from ajerni_internal.listing_photos where property_id = p_property_id)
     or cardinality(p_ids) <> (select count(*) from ajerni_internal.listing_photos where property_id = p_property_id and id = any(p_ids)) then
    raise exception 'Listing photo set changed';
  end if;
  update ajerni_internal.listing_photos photo set position = ordered.position::smallint
    from unnest(p_ids) with ordinality ordered(id, position)
    where photo.property_id = p_property_id and photo.id = ordered.id;
end;
$$;

create function public.delete_listing_photo(p_property_id uuid, p_photo_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  perform 1 from public.properties where id = p_property_id and owner_id = auth.uid() for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  delete from ajerni_internal.listing_photos where property_id = p_property_id and id = p_photo_id;
  if not found then return; end if;
  update ajerni_internal.listing_photos photo set position = ordered.position::smallint from (
    select id, row_number() over (order by position) as position
      from ajerni_internal.listing_photos where property_id = p_property_id
  ) ordered where photo.id = ordered.id;
end;
$$;

create function public.close_stale_listing_photo_uploads()
returns table (object_path text) language sql security definer set search_path = ''
as $$
  with candidates as (
    select upload.id from public.listing_photo_uploads upload
    where (upload.closed_at is not null or upload.expires_at + interval '24 hours' <= clock_timestamp())
      and exists (select 1 from storage.objects
        where bucket_id = 'listing-photo-quarantine' and name = upload.object_path)
    order by upload.expires_at, upload.id limit 50 for update skip locked
  )
  update public.listing_photo_uploads upload set closed_at = coalesce(upload.closed_at, clock_timestamp())
    from candidates where upload.id = candidates.id returning upload.object_path
$$;

revoke all on function public.finish_listing_photo(uuid,uuid,uuid,text), public.close_stale_listing_photo_uploads(),
  public.list_listing_photos(uuid,boolean), public.read_listing_photo(uuid,uuid,boolean),
  public.set_listing_photo_caption(uuid,uuid,text), public.order_listing_photos(uuid,uuid[]),
  public.delete_listing_photo(uuid,uuid) from public, anon, authenticated;
grant execute on function public.finish_listing_photo(uuid,uuid,uuid,text), public.close_stale_listing_photo_uploads() to service_role;
grant execute on function public.list_listing_photos(uuid,boolean), public.read_listing_photo(uuid,uuid,boolean) to anon, authenticated;
grant execute on function public.set_listing_photo_caption(uuid,uuid,text), public.order_listing_photos(uuid,uuid[]),
  public.delete_listing_photo(uuid,uuid) to authenticated;

commit;
