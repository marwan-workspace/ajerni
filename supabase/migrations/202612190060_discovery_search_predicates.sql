-- Add structured property search predicates (bedrooms, bathrooms, area_sqm,
-- property_type) to listing_discovery and expose search_listing_cards_v2 +
-- owner-only set_owned_listing_specs while preserving all prior RPC signatures.
begin;

alter table ajerni_internal.listing_discovery
  add column if not exists bedrooms smallint
    check (bedrooms is null or bedrooms between 0 and 20),
  add column if not exists bathrooms smallint
    check (bathrooms is null or bathrooms between 0 and 20),
  add column if not exists area_sqm integer
    check (area_sqm is null or area_sqm between 10 and 10000),
  add column if not exists property_type text
    check (
      property_type is null
      or property_type in (
        'apartment', 'studio', 'villa', 'house',
        'duplex', 'penthouse', 'office', 'commercial'
      )
    );

create index if not exists listing_discovery_bedrooms_idx
  on ajerni_internal.listing_discovery (bedrooms)
  where bedrooms is not null;

create index if not exists listing_discovery_bathrooms_idx
  on ajerni_internal.listing_discovery (bathrooms)
  where bathrooms is not null;

create index if not exists listing_discovery_area_sqm_idx
  on ajerni_internal.listing_discovery (area_sqm)
  where area_sqm is not null;

create index if not exists listing_discovery_property_type_idx
  on ajerni_internal.listing_discovery (property_type)
  where property_type is not null;

create or replace function public.search_listing_cards_v2(
  p_id uuid,
  p_cursor uuid,
  p_limit integer,
  p_city text,
  p_purpose text,
  p_min numeric,
  p_max numeric,
  p_neighborhood text,
  p_amenities text[],
  p_center_latitude_e2 integer,
  p_center_longitude_e2 integer,
  p_radius_km integer,
  p_min_bedrooms smallint default null,
  p_min_bathrooms smallint default null,
  p_min_area_sqm integer default null,
  p_max_area_sqm integer default null,
  p_property_type text default null
)
returns table (
  id uuid,
  title varchar,
  description text,
  city varchar,
  listing_purpose public.listing_type,
  rental_price_monthly numeric,
  sale_price numeric,
  neighborhood text,
  amenities text[],
  latitude_e2 integer,
  longitude_e2 integer,
  cover_photo_id uuid,
  bedrooms smallint,
  bathrooms smallint,
  area_sqm integer,
  property_type text
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_limit is null or p_limit not between 1 and 51
     or char_length(p_city) > 100 or char_length(p_neighborhood) > 80
     or (p_purpose is not null and p_purpose not in ('rent','sale'))
     or (p_purpose is null and (p_min is not null or p_max is not null))
     or (p_min is not null and (p_min not between 0 and 999999999999.999 or scale(p_min) > 3))
     or (p_max is not null and (p_max not between 0 and 999999999999.999 or scale(p_max) > 3))
     or p_min > p_max
     or (p_amenities is not null and (cardinality(p_amenities) > 5 or array_position(p_amenities,null) is not null
       or not (p_amenities <@ array['parking','elevator','furnished','balcony','air_conditioning']::text[])))
     or (num_nonnulls(p_center_latitude_e2,p_center_longitude_e2,p_radius_km) not in (0,3))
     or p_center_latitude_e2 not between 2900 and 3360 or p_center_longitude_e2 not between 3480 and 3960
     or p_radius_km not between 1 and 100
     or (p_min_bedrooms is not null and p_min_bedrooms not between 0 and 20)
     or (p_min_bathrooms is not null and p_min_bathrooms not between 0 and 20)
     or (p_min_area_sqm is not null and p_min_area_sqm not between 10 and 10000)
     or (p_max_area_sqm is not null and p_max_area_sqm not between 10 and 10000)
     or (p_min_area_sqm is not null and p_max_area_sqm is not null and p_min_area_sqm > p_max_area_sqm)
     or (p_property_type is not null and p_property_type not in (
       'apartment','studio','villa','house','duplex','penthouse','office','commercial'
     )) then
    raise exception 'Invalid discovery filters' using errcode = '23514';
  end if;

  return query
  select
    p.id,
    p.title,
    p.description,
    p.city,
    p.listing_purpose,
    p.rental_price_monthly,
    p.sale_price,
    d.neighborhood,
    coalesce(d.amenities, '{}'::text[]),
    d.latitude_e2,
    d.longitude_e2,
    (
      select photo.id
      from public.list_listing_photos(p.id, false) photo
      where photo."position" = 1
    ) as cover_photo_id,
    d.bedrooms,
    d.bathrooms,
    d.area_sqm,
    d.property_type
  from public.properties p
  left join ajerni_internal.listing_discovery d on d.property_id = p.id
  where p.status = 'available'
    and (p_id is null or p.id = p_id)
    and (p_cursor is null or p.id > p_cursor)
    and (p_city is null or p.city = p_city)
    and (p_purpose is null or p.listing_purpose::text in (p_purpose, 'both'))
    and (p_min is null or (case p_purpose when 'rent' then p.rental_price_monthly else p.sale_price end) >= p_min)
    and (p_max is null or (case p_purpose when 'rent' then p.rental_price_monthly else p.sale_price end) <= p_max)
    and (p_neighborhood is null or ajerni_internal.discovery_neighborhood_key(d.neighborhood) = ajerni_internal.discovery_neighborhood_key(p_neighborhood))
    and (coalesce(cardinality(p_amenities), 0) = 0 or d.amenities @> p_amenities)
    and (p_radius_km is null or (
      d.latitude_e2 is not null
      and d.latitude_e2 between p_center_latitude_e2 - p_radius_km and p_center_latitude_e2 + p_radius_km
      and 6371 * acos(least(1.0, greatest(-1.0,
          sin(radians(p_center_latitude_e2 / 100.0)) * sin(radians(d.latitude_e2 / 100.0))
          + cos(radians(p_center_latitude_e2 / 100.0)) * cos(radians(d.latitude_e2 / 100.0))
            * cos(radians((d.longitude_e2 - p_center_longitude_e2) / 100.0))
        ))) <= p_radius_km
    ))
    and (p_min_bedrooms is null or d.bedrooms >= p_min_bedrooms)
    and (p_min_bathrooms is null or d.bathrooms >= p_min_bathrooms)
    and (p_min_area_sqm is null or d.area_sqm >= p_min_area_sqm)
    and (p_max_area_sqm is null or d.area_sqm <= p_max_area_sqm)
    and (p_property_type is null or d.property_type = p_property_type)
  order by p.id
  limit p_limit;
end;
$$;

revoke all on function public.search_listing_cards_v2(
  uuid, uuid, integer, text, text, numeric, numeric, text, text[],
  integer, integer, integer, smallint, smallint, integer, integer, text
) from public;
grant execute on function public.search_listing_cards_v2(
  uuid, uuid, integer, text, text, numeric, numeric, text, text[],
  integer, integer, integer, smallint, smallint, integer, integer, text
) to anon, authenticated;

create or replace function public.set_owned_listing_specs(
  p_id uuid,
  p_bedrooms smallint,
  p_bathrooms smallint,
  p_area_sqm integer,
  p_property_type text
)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if (p_bedrooms is not null and p_bedrooms not between 0 and 20)
     or (p_bathrooms is not null and p_bathrooms not between 0 and 20)
     or (p_area_sqm is not null and p_area_sqm not between 10 and 10000)
     or (p_property_type is not null and p_property_type not in (
       'apartment','studio','villa','house','duplex','penthouse','office','commercial'
     )) then
    raise exception 'Invalid listing specs' using errcode = '23514';
  end if;

  if not exists (
    select 1
    from public.properties p
    where p.id = p_id
      and p.owner_id = v_uid
      and p.status in ('draft', 'available', 'reserved')
  ) then
    raise exception 'Listing not found' using errcode = 'P0002';
  end if;

  insert into ajerni_internal.listing_discovery (
    property_id, bedrooms, bathrooms, area_sqm, property_type
  )
  values (p_id, p_bedrooms, p_bathrooms, p_area_sqm, p_property_type)
  on conflict (property_id) do update
    set bedrooms = excluded.bedrooms,
        bathrooms = excluded.bathrooms,
        area_sqm = excluded.area_sqm,
        property_type = excluded.property_type;
end;
$$;

revoke all on function public.set_owned_listing_specs(uuid, smallint, smallint, integer, text) from public;
grant execute on function public.set_owned_listing_specs(uuid, smallint, smallint, integer, text) to authenticated;

commit;
