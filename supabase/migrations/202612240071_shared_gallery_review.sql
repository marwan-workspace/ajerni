-- Count distinct processed images once per listing. Retain the old queue for
-- clients that cannot explain a same-city match. Apply limits after filtering.
begin;
set local lock_timeout = '5s';
create function ajerni_internal.photo_reuse_queue(include_gallery boolean)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  reviewer uuid := auth.uid();
begin
  if not public.has_listing_moderation_access() then
    raise exception 'Listing reviewer assignment required' using errcode = '42501';
  end if;

  return jsonb_build_object('items', coalesce((
    with candidates as materialized (
      select p.id, p.owner_id, p.title, p.city, lower(btrim(p.city)) as city_key, p.updated_at
      from public.properties p
      where p.status = 'available' and p.listing_purpose in ('rent', 'both')
        and p.owner_id <> reviewer and length(btrim(p.city)) > 0
        and exists (
          select 1 from ajerni_internal.listing_photos photo where photo.property_id = p.id
        )
      order by p.updated_at desc, p.id
      limit 60
    ),
    fingerprints as materialized (
      select distinct photo.property_id, photo.content_sha256 as fingerprint
      from candidates listing
      join ajerni_internal.listing_photos photo on photo.property_id = listing.id
    ),
    listing_pairs as (
      select first_photo.property_id as first_id, second_photo.property_id as second_id,
             count(*) as matched_photos
      from fingerprints first_photo
      join fingerprints second_photo
        on second_photo.fingerprint = first_photo.fingerprint
        and first_photo.property_id < second_photo.property_id
      group by first_photo.property_id, second_photo.property_id
    )
    select jsonb_agg(jsonb_build_object(
      'reason', reason,
      'first', jsonb_build_object('id', a_id, 'title', a_title, 'city', a_city),
      'second', jsonb_build_object('id', b_id, 'title', b_title, 'city', b_city)
    ) order by updated_at desc, a_id, b_id)
    from (
      select case when a.city_key <> b.city_key then 'same_photo_different_city'
                  else 'shared_gallery' end as reason,
             a.id as a_id, a.title as a_title, a.city as a_city,
             b.id as b_id, b.title as b_title, b.city as b_city,
             greatest(a.updated_at, b.updated_at) as updated_at
      from listing_pairs pair
      join candidates a on a.id = pair.first_id
      join candidates b on b.id = pair.second_id
      where a.city_key <> b.city_key
         or (include_gallery and a.owner_id <> b.owner_id and pair.matched_photos >= 2)
      order by updated_at desc, a.id, b.id
      limit 20
    ) signals
  ), '[]'::jsonb));
end;
$$;

revoke all on function ajerni_internal.photo_reuse_queue(boolean) from public, anon, authenticated;

create or replace function public.list_false_listing_signals()
returns jsonb language sql stable security definer set search_path = ''
as $$ select ajerni_internal.photo_reuse_queue(false) $$;

create function public.list_listing_photo_reuse()
returns jsonb language sql stable security definer set search_path = ''
as $$ select ajerni_internal.photo_reuse_queue(true) $$;

revoke all on function public.list_listing_photo_reuse() from public, anon, authenticated;
grant execute on function public.list_listing_photo_reuse() to authenticated;
commit;
