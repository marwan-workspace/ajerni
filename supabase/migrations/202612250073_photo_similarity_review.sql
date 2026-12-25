-- Reviewer-only reads so the API can flag listings whose photos look alike.
-- Same listing set as the exact-photo queue; a signal for staff, never an action.
begin;
set local lock_timeout = '5s';

create or replace function public.list_photo_review_candidates()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  reviewer uuid := auth.uid();
begin
  if not public.has_listing_moderation_access() then
    raise exception 'Listing reviewer assignment required' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', p.id, 'ownerId', p.owner_id, 'title', p.title, 'city', p.city,
      'bedrooms', d.bedrooms, 'area', d.area_sqm,
      'photos', (select jsonb_agg(distinct encode(photo.content_sha256, 'hex'))
                 from ajerni_internal.listing_photos photo where photo.property_id = p.id)
    ) order by p.updated_at desc, p.id)
    from (
      select * from public.properties p
      where p.status = 'available' and p.listing_purpose in ('rent', 'both')
        and p.owner_id <> reviewer and length(btrim(p.city)) > 0
        and exists (select 1 from ajerni_internal.listing_photos photo where photo.property_id = p.id)
      order by p.updated_at desc, p.id
      limit 60
    ) p
    left join ajerni_internal.listing_discovery d on d.property_id = p.id
  ), '[]'::jsonb);
end;
$$;

create or replace function public.read_photo_review_images(p_hashes text[])
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  if not public.has_listing_moderation_access() then
    raise exception 'Listing reviewer assignment required' using errcode = '42501';
  end if;
  if coalesce(cardinality(p_hashes), 0) > 20 then
    raise exception 'Too many photos' using errcode = '23514';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('hash', hash, 'image', image))
    from (
      select distinct on (photo.content_sha256)
             encode(photo.content_sha256, 'hex') as hash,
             encode(photo.image_bytes, 'base64') as image
      from ajerni_internal.listing_photos photo
      join public.properties p on p.id = photo.property_id
      where p.status = 'available' and p.listing_purpose in ('rent', 'both')
        and encode(photo.content_sha256, 'hex') = any (p_hashes)
      order by photo.content_sha256
    ) images
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.list_photo_review_candidates(), public.read_photo_review_images(text[])
  from public, anon, authenticated;
grant execute on function public.list_photo_review_candidates(), public.read_photo_review_images(text[])
  to authenticated;
notify pgrst, 'reload schema';
commit;
