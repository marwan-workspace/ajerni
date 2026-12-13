begin;

alter table public.saved_searches add column alerts_enabled boolean not null default false;

create index saved_searches_alert_filters_idx on public.saved_searches (city, purpose)
  where alerts_enabled;

drop function public.read_saved_searches(uuid, integer);
create function public.read_saved_searches(p_cursor uuid, p_limit integer)
returns table (
  id uuid, name text, city text, purpose text,
  min_price_jod text, max_price_jod text, alerts_enabled boolean
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_limit is null or p_limit not between 1 and 51 then
    raise exception 'Invalid saved search page' using errcode = '23514';
  end if;
  return query select s.id, s.name, s.city, s.purpose,
    s.min_price_jod::text, s.max_price_jod::text, s.alerts_enabled
    from public.saved_searches s where s.profile_id = (select auth.uid())
      and (p_cursor is null or s.id > p_cursor)
    order by s.id limit p_limit;
end;
$$;

create function public.set_saved_search_alerts(p_id uuid, p_enabled boolean)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if p_enabled is null then
    raise exception 'Alert preference is required' using errcode = '23514';
  end if;
  update public.saved_searches set alerts_enabled = p_enabled
    where profile_id = auth.uid() and id = p_id;
  if not found then
    raise exception 'Saved search not found' using errcode = 'P0002';
  end if;
end;
$$;

revoke all on function public.read_saved_searches(uuid, integer), public.set_saved_search_alerts(uuid, boolean)
  from public, anon, authenticated;
grant execute on function public.read_saved_searches(uuid, integer), public.set_saved_search_alerts(uuid, boolean)
  to authenticated;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'offer_received','offer_countered','offer_accepted','offer_rejected','offer_withdrawn',
  'message_received','viewing_requested','viewing_confirmed','viewing_declined','viewing_cancelled',
  'viewing_reminder','contract_version_reviewed','maintenance_requested','maintenance_acknowledged',
  'maintenance_scheduled','maintenance_completed','saved_search_match'
));

create function ajerni_internal.notify_saved_search_match()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status is distinct from 'available' then return new; end if;
  if tg_op = 'UPDATE' then
    if old.status = 'available' then return new; end if;
  end if;

  insert into public.notifications (recipient_id, event_key, kind, resource_id)
  select distinct matching.profile_id,
    'saved-search-match:' || matching.profile_id || ':' || new.id,
    'saved_search_match', new.id
  from (
    select s.profile_id
    from public.saved_searches s
    cross join lateral (
      select case s.purpose when 'rent' then new.rental_price_monthly
        when 'sale' then new.sale_price end as price
    ) selected
    where s.alerts_enabled
      and s.profile_id <> new.owner_id
      and (s.city is null or s.city = new.city)
      and (s.purpose is null or new.listing_purpose::text in (s.purpose, 'both'))
      and (s.min_price_jod is null or selected.price >= s.min_price_jod)
      and (s.max_price_jod is null or selected.price <= s.max_price_jod)
    order by s.profile_id, s.id
    for share of s
  ) matching
  on conflict (event_key) do nothing;
  return new;
end;
$$;

revoke all on function ajerni_internal.notify_saved_search_match() from public, anon, authenticated;
create trigger inbox_saved_search_match after insert or update of status on public.properties
  for each row execute function ajerni_internal.notify_saved_search_match();

commit;
