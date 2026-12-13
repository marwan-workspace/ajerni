begin;

create table public.saved_searches (
  profile_id uuid not null references public.profiles(id) on delete cascade,
  id uuid not null,
  name text not null check (char_length(name) between 1 and 70 and name ~ '[^[:space:]]'),
  city text check (char_length(city) between 1 and 100 and city ~ '[^[:space:]]'),
  purpose text check (purpose in ('rent', 'sale')),
  min_price_jod numeric check (
    min_price_jod >= 0 and min_price_jod < 1000000000000
    and min_price_jod = trunc(min_price_jod, 2) and scale(min_price_jod) <= 3
  ),
  max_price_jod numeric check (
    max_price_jod >= 0 and max_price_jod < 1000000000000
    and max_price_jod = trunc(max_price_jod, 2) and scale(max_price_jod) <= 3
  ),
  primary key (profile_id, id),
  check (purpose is not null or (min_price_jod is null and max_price_jod is null)),
  check (min_price_jod <= max_price_jod)
);

alter table public.saved_searches enable row level security;
revoke all on public.saved_searches from public, anon, authenticated;

create function public.read_saved_searches(p_cursor uuid, p_limit integer)
returns table (id uuid, name text, city text, purpose text, min_price_jod text, max_price_jod text)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_limit is null or p_limit not between 1 and 51 then
    raise exception 'Invalid saved search page' using errcode = '23514';
  end if;
  return query select s.id, s.name, s.city, s.purpose, s.min_price_jod::text, s.max_price_jod::text
    from public.saved_searches s where s.profile_id = (select auth.uid())
      and (p_cursor is null or s.id > p_cursor)
    order by s.id limit p_limit;
end;
$$;

create function public.put_saved_search(
  p_id uuid, p_name text, p_city text, p_purpose text, p_min_price_jod numeric, p_max_price_jod numeric
)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if not exists (select 1 from public.profiles where id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;
  if p_id is null or p_name is null then
    raise exception 'Invalid saved search' using errcode = '23514';
  end if;
  insert into public.saved_searches (profile_id, id, name, city, purpose, min_price_jod, max_price_jod)
  values (actor, p_id, btrim(p_name), nullif(btrim(p_city), ''), p_purpose, p_min_price_jod, p_max_price_jod)
  on conflict (profile_id, id) do update set
    name = excluded.name, city = excluded.city, purpose = excluded.purpose,
    min_price_jod = excluded.min_price_jod, max_price_jod = excluded.max_price_jod;
end;
$$;

create function public.remove_saved_search(p_id uuid)
returns void language sql security definer set search_path = ''
as $$
  delete from public.saved_searches where profile_id = auth.uid() and id = p_id;
$$;

revoke all on function public.read_saved_searches(uuid, integer),
  public.put_saved_search(uuid, text, text, text, numeric, numeric), public.remove_saved_search(uuid)
  from public, anon, authenticated;
grant execute on function public.read_saved_searches(uuid, integer),
  public.put_saved_search(uuid, text, text, text, numeric, numeric), public.remove_saved_search(uuid)
  to authenticated;

commit;
