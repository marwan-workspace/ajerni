begin;

create function ajerni_internal.discovery_neighborhood_key(p_value text)
returns text language sql immutable strict set search_path = ''
as $$
  select case label
    when 'جبل عمان' then 'jabal amman'
    when 'عبدون' then 'abdoun'
    when 'الصويفيه' then 'sweifieh'
    when 'الصويفية' then 'sweifieh'
    when 'swefieh' then 'sweifieh'
    when 'خلدا' then 'khalda'
    when 'دابوق' then 'dabouq'
    when 'الشميساني' then 'shmeisani'
    when 'الجبيهه' then 'jubeiha'
    when 'الجبيهة' then 'jubeiha'
    when 'seventh circle' then '7th circle'
    when 'circle 7' then '7th circle'
    when 'الدوار السابع' then '7th circle'
    when 'دوار السابع' then '7th circle'
    when 'الدوار 7' then '7th circle'
    when 'دوار 7' then '7th circle'
    else label
  end
  from (select btrim(regexp_replace(lower(translate(
    translate(p_value,'أإآٱىًٌٍَُِّْٰـ','ااااي'),
    '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹','01234567890123456789'
  )), '[[:space:]]+', ' ', 'g')) as label) cleaned;
$$;

revoke all on function ajerni_internal.discovery_neighborhood_key(text) from public, anon, authenticated;
create index listing_discovery_neighborhood_key_idx
  on ajerni_internal.listing_discovery(ajerni_internal.discovery_neighborhood_key(neighborhood));

create or replace function public.search_available_properties(
  p_id uuid, p_cursor uuid, p_limit integer, p_city text, p_purpose text, p_min numeric, p_max numeric,
  p_neighborhood text, p_amenities text[], p_center_latitude_e2 integer, p_center_longitude_e2 integer, p_radius_km integer
)
returns table (id uuid, title varchar, description text, city varchar, listing_purpose public.listing_type,
  rental_price_monthly numeric, sale_price numeric, neighborhood text, amenities text[], latitude_e2 integer, longitude_e2 integer)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_limit is null or p_limit not between 1 and 51
     or char_length(p_city) > 100 or char_length(p_neighborhood) > 80
     or (p_purpose is not null and p_purpose not in ('rent','sale'))
     or (p_purpose is null and (p_min is not null or p_max is not null))
     or (p_min is not null and p_min not between 0 and 999999999999.99)
     or (p_max is not null and p_max not between 0 and 999999999999.99)
     or p_min > p_max
     or (p_amenities is not null and (cardinality(p_amenities) > 5 or array_position(p_amenities,null) is not null
       or not (p_amenities <@ array['parking','elevator','furnished','balcony','air_conditioning']::text[])))
     or (num_nonnulls(p_center_latitude_e2,p_center_longitude_e2,p_radius_km) not in (0,3))
     or p_center_latitude_e2 not between 2900 and 3360 or p_center_longitude_e2 not between 3480 and 3960
     or p_radius_km not between 1 and 100 then
    raise exception 'Invalid discovery filters' using errcode = '23514';
  end if;
  return query select p.id,p.title,p.description,p.city,p.listing_purpose,p.rental_price_monthly,p.sale_price,
    d.neighborhood,coalesce(d.amenities,'{}'::text[]),d.latitude_e2,d.longitude_e2
  from public.properties p left join ajerni_internal.listing_discovery d on d.property_id = p.id
  where p.status = 'available' and (p_id is null or p.id = p_id) and (p_cursor is null or p.id > p_cursor)
    and (p_city is null or p.city = p_city)
    and (p_purpose is null or p.listing_purpose::text in (p_purpose,'both'))
    and (p_min is null or (case p_purpose when 'rent' then p.rental_price_monthly else p.sale_price end) >= p_min)
    and (p_max is null or (case p_purpose when 'rent' then p.rental_price_monthly else p.sale_price end) <= p_max)
    and (p_neighborhood is null or ajerni_internal.discovery_neighborhood_key(d.neighborhood) = ajerni_internal.discovery_neighborhood_key(p_neighborhood))
    and (coalesce(cardinality(p_amenities),0) = 0 or d.amenities @> p_amenities)
    and (p_radius_km is null or (
      d.latitude_e2 is not null
      and d.latitude_e2 between p_center_latitude_e2 - p_radius_km and p_center_latitude_e2 + p_radius_km
      and 6371 * acos(least(1.0, greatest(-1.0,
          sin(radians(p_center_latitude_e2 / 100.0)) * sin(radians(d.latitude_e2 / 100.0))
          + cos(radians(p_center_latitude_e2 / 100.0)) * cos(radians(d.latitude_e2 / 100.0))
            * cos(radians((d.longitude_e2 - p_center_longitude_e2) / 100.0))
        ))) <= p_radius_km
    ))
  order by p.id limit p_limit;
end;
$$;

commit;
