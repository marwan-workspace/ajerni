begin;

create table ajerni_internal.favorite_collections (
  profile_id uuid not null references public.profiles(id) on delete cascade,
  id uuid not null,
  name text not null check (char_length(name) between 1 and 60),
  primary key (profile_id, id)
);
create unique index favorite_collections_name_idx on ajerni_internal.favorite_collections(profile_id, lower(name));

create table ajerni_internal.favorite_collection_items (
  profile_id uuid not null,
  collection_id uuid not null,
  property_id uuid not null,
  primary key (profile_id, collection_id, property_id),
  foreign key (profile_id, collection_id) references ajerni_internal.favorite_collections(profile_id, id) on delete cascade,
  foreign key (profile_id, property_id) references public.property_favorites(profile_id, property_id) on delete cascade
);
create index favorite_collection_items_favorite_idx on ajerni_internal.favorite_collection_items(profile_id, property_id);

revoke all on ajerni_internal.favorite_collections, ajerni_internal.favorite_collection_items from public, anon, authenticated;

create function public.list_favorite_collections(p_property_id uuid)
returns table (id uuid, name text, listing_count integer, contains_listing boolean)
language sql stable security definer set search_path = ''
as $$
  select c.id, c.name, count(p.id)::integer,
    coalesce(bool_or(p.id = p_property_id), false)
  from ajerni_internal.favorite_collections c
  left join ajerni_internal.favorite_collection_items item on (item.profile_id, item.collection_id) = (c.profile_id, c.id)
  left join public.properties p on p.id = item.property_id and p.status = 'available'
  where c.profile_id = (select auth.uid())
  group by c.profile_id, c.id order by lower(c.name), c.id
$$;

create function public.save_favorite_collection(p_id uuid, p_name text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  clean_name text := regexp_replace(p_name, '^[[:space:]]+|[[:space:]]+$', '', 'g');
begin
  if not exists (select 1 from public.profiles where id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;
  if p_id is null or clean_name is null or char_length(clean_name) not between 1 and 60 then
    raise exception 'Invalid collection name' using errcode = '23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('favorite-collections:' || actor::text, 0));
  if not exists (select 1 from ajerni_internal.favorite_collections where profile_id = actor and id = p_id)
    and (select count(*) from ajerni_internal.favorite_collections where profile_id = actor) >= 24 then
    raise exception 'Favorite collection limit reached';
  end if;
  insert into ajerni_internal.favorite_collections as c (profile_id, id, name)
    values (actor, p_id, clean_name)
    on conflict (profile_id, id) do update set name = excluded.name where c.name is distinct from excluded.name;
exception when unique_violation then
  raise exception 'A collection with that name already exists';
end;
$$;

create function public.delete_favorite_collection(p_id uuid)
returns void language sql security definer set search_path = ''
as $$
  delete from ajerni_internal.favorite_collections where profile_id = auth.uid() and id = p_id
$$;

create function public.read_favorite_collection(p_collection_id uuid, p_cursor uuid, p_limit integer)
returns table (id uuid, title varchar, description text, city varchar, listing_purpose public.listing_type,
  rental_price_monthly numeric, sale_price numeric)
language plpgsql stable security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if p_limit is null or p_limit not between 1 and 51 then
    raise exception 'Invalid collection page' using errcode = '23514';
  end if;
  if not exists (select 1 from ajerni_internal.favorite_collections c where c.profile_id = actor and c.id = p_collection_id) then
    raise exception 'Collection not found' using errcode = 'P0002';
  end if;
  return query select p.id,p.title,p.description,p.city,p.listing_purpose,p.rental_price_monthly,p.sale_price
    from ajerni_internal.favorite_collection_items item join public.properties p on p.id = item.property_id
    where item.profile_id = actor and item.collection_id = p_collection_id and p.status = 'available'
      and (p_cursor is null or item.property_id > p_cursor)
    order by item.property_id limit p_limit;
end;
$$;

create function public.set_favorite_collection_item(p_collection_id uuid, p_property_id uuid, p_saved boolean)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if p_property_id is null or p_saved is null then raise exception 'Invalid membership' using errcode = '23514'; end if;
  perform 1 from ajerni_internal.favorite_collections where profile_id = actor and id = p_collection_id for key share;
  if not found then raise exception 'Collection not found' using errcode = 'P0002'; end if;
  if not p_saved then
    delete from ajerni_internal.favorite_collection_items
      where profile_id = actor and collection_id = p_collection_id and property_id = p_property_id;
    return;
  end if;
  perform 1 from public.properties where id = p_property_id and status = 'available' for share;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  perform 1 from public.property_favorites where profile_id = actor and property_id = p_property_id for key share;
  if not found then raise exception 'Save this listing first' using errcode = 'P0002'; end if;
  insert into ajerni_internal.favorite_collection_items values (actor, p_collection_id, p_property_id) on conflict do nothing;
end;
$$;

revoke all on function public.list_favorite_collections(uuid), public.save_favorite_collection(uuid,text),
  public.delete_favorite_collection(uuid), public.read_favorite_collection(uuid,uuid,integer),
  public.set_favorite_collection_item(uuid,uuid,boolean) from public, anon, authenticated;
grant execute on function public.list_favorite_collections(uuid), public.save_favorite_collection(uuid,text),
  public.delete_favorite_collection(uuid), public.read_favorite_collection(uuid,uuid,integer),
  public.set_favorite_collection_item(uuid,uuid,boolean) to authenticated;

commit;
