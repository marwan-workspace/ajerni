begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('listing-photo-quarantine', 'listing-photo-quarantine', false,
  5242880, array['image/jpeg', 'image/png']);

create table public.listing_photo_uploads (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties(id) on delete restrict,
  owner_id uuid not null references public.profiles(id) on delete restrict,
  request_id uuid not null,
  slot smallint not null check (slot between 1 and 8),
  content_type text not null check (content_type in ('image/jpeg', 'image/png')),
  object_path text generated always as (property_id::text || '/' || id::text ||
    case when content_type = 'image/jpeg' then '.jpg' else '.png' end) stored unique,
  expires_at timestamptz not null,
  unique (owner_id, request_id),
  unique (property_id, slot)
);

alter table public.listing_photo_uploads enable row level security;
revoke all on public.listing_photo_uploads from public, anon, authenticated;

-- Keep this bucket private even where other Storage policies are permissive.
create policy listing_photos_hide_bucket on storage.buckets
  as restrictive for all to public
  using (id <> 'listing-photo-quarantine')
  with check (id <> 'listing-photo-quarantine');
create policy listing_photos_hide_objects on storage.objects
  as restrictive for select to public using (bucket_id <> 'listing-photo-quarantine');
create policy listing_photos_no_overwrites on storage.objects
  as restrictive for update to public
  using (bucket_id <> 'listing-photo-quarantine')
  with check (bucket_id <> 'listing-photo-quarantine');
create policy listing_photos_no_deletes on storage.objects
  as restrictive for delete to public using (bucket_id <> 'listing-photo-quarantine');

create function ajerni_internal.can_upload_listing_photo(p_path text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  listing_id uuid;
begin
  if actor is null or storage.allow_only_operation('object.upload') is not true then
    return false;
  end if;
  select property_id into listing_id from public.listing_photo_uploads
    where object_path = p_path and owner_id = actor;
  if not found then return false; end if;

  -- Match the reservation lock order. An archive that wins the property lock
  -- closes the upload, and reclaiming a slot cannot race an authorized insert.
  perform 1 from public.properties
    where id = listing_id and owner_id = actor and status in ('draft', 'available') for share;
  if not found then return false; end if;

  perform 1 from public.listing_photo_uploads
    where property_id = listing_id and owner_id = actor and object_path = p_path
      and expires_at > clock_timestamp() for share;
  return found;
end;
$$;

grant execute on function ajerni_internal.can_upload_listing_photo(text) to public;
create policy listing_photos_scoped_upload on storage.objects
  as restrictive for insert to public with check (
    bucket_id <> 'listing-photo-quarantine'
    or ajerni_internal.can_upload_listing_photo(name)
  );
create policy listing_photos_authenticated_upload on storage.objects
  for insert to authenticated with check (bucket_id = 'listing-photo-quarantine');

create function public.reserve_listing_photo(p_property_id uuid, p_request_id uuid, p_content_type text)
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
    if listing_status in ('draft', 'available') and upload.expires_at <= clock_timestamp() and not exists (
      select 1 from storage.objects where bucket_id = 'listing-photo-quarantine' and name = upload.object_path
    ) then
      update public.listing_photo_uploads set expires_at = clock_timestamp() + interval '15 minutes' where id = upload.id;
    end if;
    return upload.id;
  end if;
  if listing_status not in ('draft', 'available') then raise exception 'Listing is closed to photo uploads'; end if;

  -- Only reclaim expired reservations that never stored a file. Keep uploaded
  -- slots occupied until the media processor or retention operation handles them.
  delete from public.listing_photo_uploads as old
    where old.property_id = p_property_id and old.expires_at <= clock_timestamp()
      and not exists (select 1 from storage.objects
        where bucket_id = 'listing-photo-quarantine' and name = old.object_path);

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

create function public.listing_photo_receipt(p_property_id uuid, p_upload_id uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', upload.id, 'propertyId', upload.property_id, 'bucket', 'listing-photo-quarantine',
    'objectPath', upload.object_path, 'contentType', upload.content_type, 'expiresAt', upload.expires_at,
    'status', case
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

revoke all on function public.reserve_listing_photo(uuid,uuid,text),
  public.listing_photo_receipt(uuid,uuid) from public, anon, authenticated;
grant execute on function public.reserve_listing_photo(uuid,uuid,text),
  public.listing_photo_receipt(uuid,uuid) to authenticated;

commit;
