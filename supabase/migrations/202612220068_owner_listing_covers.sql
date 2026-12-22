-- Preserve the existing RPC and both ownership checks. No public photo access is added.
begin;
create function public.read_owned_properties_with_covers(
  p_cursor uuid, p_id uuid, p_status public.property_status, p_limit integer
) returns table (
  id uuid, title varchar, description text, city varchar, listing_purpose public.listing_type,
  rental_price_monthly numeric, sale_price numeric, address_line text,
  status public.property_status, cover_photo_id uuid
) language sql stable security invoker set search_path = '' as $$
  select listing.*, (
    select photo.id from public.list_listing_photos(listing.id, true) photo
    order by photo."position" limit 1
  )
  from public.read_owned_properties(p_cursor,p_id,p_status,p_limit) listing
  order by listing.id
$$;
revoke all on function public.read_owned_properties_with_covers(uuid,uuid,public.property_status,integer)
  from public, anon, authenticated;
grant execute on function public.read_owned_properties_with_covers(uuid,uuid,public.property_status,integer)
  to authenticated;
notify pgrst, 'reload schema';
commit;
