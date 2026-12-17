begin;

-- Keep the previous RPC available to existing callers. Both functions below
-- enforce public visibility on the same snapshot, including archived listings.
create function public.search_listing_cards(
  p_id uuid, p_cursor uuid, p_limit integer, p_city text, p_purpose text,
  p_min numeric, p_max numeric, p_neighborhood text, p_amenities text[],
  p_center_latitude_e2 integer, p_center_longitude_e2 integer, p_radius_km integer
)
returns table (
  id uuid, title varchar, description text, city varchar, listing_purpose public.listing_type,
  rental_price_monthly numeric, sale_price numeric, neighborhood text, amenities text[],
  latitude_e2 integer, longitude_e2 integer, cover_photo_id uuid
)
language sql stable security invoker set search_path = ''
as $$
  select listing.*, (
    select photo.id from public.list_listing_photos(listing.id, false) photo
    where photo."position" = 1
  )
  from public.search_available_properties(
    p_id, p_cursor, p_limit, p_city, p_purpose, p_min, p_max, p_neighborhood,
    p_amenities, p_center_latitude_e2, p_center_longitude_e2, p_radius_km
  ) listing
  order by listing.id
$$;

revoke all on function public.search_listing_cards(uuid,uuid,integer,text,text,numeric,numeric,text,text[],integer,integer,integer) from public;
grant execute on function public.search_listing_cards(uuid,uuid,integer,text,text,numeric,numeric,text,text[],integer,integer,integer) to anon, authenticated;
commit;
