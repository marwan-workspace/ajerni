begin;

create table public.property_favorites (
  profile_id uuid not null references public.profiles(id) on delete cascade,
  property_id uuid not null references public.properties(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (profile_id, property_id)
);
create index property_favorites_property_idx on public.property_favorites(property_id);
alter table public.property_favorites enable row level security;
revoke all on public.property_favorites from public, anon, authenticated;

create function public.read_property_favorites(p_cursor uuid, p_limit integer)
returns table (id uuid, title varchar, description text, city varchar, listing_purpose public.listing_type,
  rental_price_monthly numeric, sale_price numeric)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_limit is null or p_limit not between 1 and 51 then
    raise exception 'Invalid favorites page' using errcode = '23514';
  end if;
  return query
    select p.id,p.title,p.description,p.city,p.listing_purpose,p.rental_price_monthly,p.sale_price
    from public.property_favorites f join public.properties p on p.id = f.property_id
    where f.profile_id = (select auth.uid()) and p.status = 'available' and (p_cursor is null or f.property_id > p_cursor)
    order by f.property_id limit p_limit;
end;
$$;

create function public.save_property_favorite(p_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if not exists(select 1 from public.profiles where id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;
  if exists(select 1 from public.property_favorites where profile_id = actor and property_id = p_id) then return; end if;
  perform 1 from public.properties where id = p_id and status = 'available' for share;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  insert into public.property_favorites (profile_id, property_id) values (actor, p_id) on conflict do nothing;
end;
$$;

create function public.remove_property_favorite(p_id uuid)
returns void language sql security definer set search_path = ''
as $$
  delete from public.property_favorites where profile_id = auth.uid() and property_id = p_id;
$$;

revoke all on function public.read_property_favorites(uuid,integer),public.save_property_favorite(uuid),
  public.remove_property_favorite(uuid) from public, anon, authenticated;
grant execute on function public.read_property_favorites(uuid,integer),public.save_property_favorite(uuid),
  public.remove_property_favorite(uuid) to authenticated;

commit;
