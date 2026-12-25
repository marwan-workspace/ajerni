-- A home leaves public search once reserved. The two people in an offer or
-- contract about it may still see its name, size and cover photo.
create function public.read_deal_home(p_property_id uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'title', p.title, 'city', p.city, 'neighborhood', d.neighborhood,
    'bedrooms', d.bedrooms, 'bathrooms', d.bathrooms, 'areaSqm', d.area_sqm,
    'monthlyRent', p.rental_price_monthly,
    'cover', (select replace(encode(photo.image_bytes, 'base64'), E'\n', '')
      from ajerni_internal.listing_photos photo
      where photo.property_id = p.id order by photo.position limit 1))
  from public.properties p
  left join ajerni_internal.listing_discovery d on d.property_id = p.id
  where p.id = p_property_id and (
    p.owner_id = auth.uid()
    or exists (select 1 from public.contracts c
      where c.property_id = p.id and auth.uid() in (c.lessor_id, c.tenant_id))
    or exists (select 1 from public.rental_offers o
      where o.property_id = p.id and auth.uid() in (o.lessor_id, o.bidder_id)))
$$;

revoke all on function public.read_deal_home(uuid) from public, anon;
grant execute on function public.read_deal_home(uuid) to authenticated;
