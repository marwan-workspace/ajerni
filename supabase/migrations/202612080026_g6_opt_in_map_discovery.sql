begin;

create table ajerni_internal.listing_discovery (
  property_id uuid primary key references public.properties(id) on delete cascade,
  neighborhood text check (char_length(neighborhood) between 1 and 80),
  amenities text[] not null default '{}' check (
    cardinality(amenities) <= 5 and array_position(amenities, null) is null
    and amenities <@ array['parking','elevator','furnished','balcony','air_conditioning']::text[]
  ),
  latitude_e2 integer,
  longitude_e2 integer,
  check ((latitude_e2 is null and longitude_e2 is null)
    or (latitude_e2 is not null and longitude_e2 is not null and latitude_e2 between 2900 and 3360
      and longitude_e2 between 3480 and 3960 and latitude_e2 % 2 = 0 and longitude_e2 % 2 = 0))
);
revoke all on ajerni_internal.listing_discovery from public, anon, authenticated;
create index listing_discovery_neighborhood_idx on ajerni_internal.listing_discovery(lower(neighborhood));
create index listing_discovery_amenities_idx on ajerni_internal.listing_discovery using gin(amenities);
create index listing_discovery_public_pin_idx on ajerni_internal.listing_discovery(latitude_e2, longitude_e2)
  where latitude_e2 is not null;

create function public.read_owned_listing_discovery(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  details jsonb;
begin
  select jsonb_build_object('neighborhood',d.neighborhood,'amenities',coalesce(d.amenities,'{}'::text[]),
    'latitudeE2',d.latitude_e2,'longitudeE2',d.longitude_e2)
  into details from public.properties p left join ajerni_internal.listing_discovery d on d.property_id = p.id
  where p.id = p_id and p.owner_id = auth.uid();
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  return details;
end;
$$;

create function public.set_owned_listing_discovery(p_id uuid, p_neighborhood text, p_amenities text[],
  p_latitude_e2 integer, p_longitude_e2 integer)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  listing_status public.property_status;
begin
  select status into listing_status from public.properties where id = p_id and owner_id = auth.uid() for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  if listing_status not in ('draft','available') and p_latitude_e2 is not null then
    raise exception 'Listing is closed to map publication';
  end if;
  if p_amenities is null then raise exception 'Invalid amenities' using errcode = '23514'; end if;
  insert into ajerni_internal.listing_discovery (property_id, neighborhood, amenities, latitude_e2, longitude_e2)
    values (p_id, nullif(btrim(p_neighborhood), ''), array(select distinct value from unnest(p_amenities) value order by value),
      p_latitude_e2,p_longitude_e2)
    on conflict (property_id) do update set neighborhood=excluded.neighborhood, amenities=excluded.amenities,
      latitude_e2=excluded.latitude_e2, longitude_e2=excluded.longitude_e2;
end;
$$;

create function public.search_available_properties(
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
    and (p_neighborhood is null or lower(d.neighborhood) = lower(p_neighborhood))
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

revoke all on function public.read_owned_listing_discovery(uuid), public.set_owned_listing_discovery(uuid,text,text[],integer,integer),
  public.search_available_properties(uuid,uuid,integer,text,text,numeric,numeric,text,text[],integer,integer,integer) from public, anon, authenticated;
grant execute on function public.read_owned_listing_discovery(uuid), public.set_owned_listing_discovery(uuid,text,text[],integer,integer) to authenticated;
grant execute on function public.search_available_properties(uuid,uuid,integer,text,text,numeric,numeric,text,text[],integer,integer,integer) to anon, authenticated;

commit;
