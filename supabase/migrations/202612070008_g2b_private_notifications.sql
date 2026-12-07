begin;

create schema if not exists ajerni_internal;
revoke all on schema ajerni_internal from public, anon, authenticated;

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  notification_no bigint generated always as identity,
  notification_cursor text generated always as (notification_no::text) stored,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  event_key text not null unique,
  kind text not null check (kind in (
    'offer_received', 'offer_countered', 'offer_accepted', 'offer_rejected', 'offer_withdrawn',
    'message_received', 'viewing_requested', 'viewing_confirmed', 'viewing_declined',
    'viewing_cancelled', 'contract_version_reviewed'
  )),
  resource_id uuid not null,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index notifications_inbox_idx on public.notifications(recipient_id, notification_no desc);
create index notifications_unread_idx
  on public.notifications(recipient_id, notification_no desc) where read_at is null;

alter table public.notifications enable row level security;
revoke all on public.notifications from public, anon, authenticated;
revoke all on sequence public.notifications_notification_no_seq from public, anon, authenticated;
grant select (id, notification_no, notification_cursor, kind, resource_id, created_at, read_at)
  on public.notifications to authenticated;
create policy notifications_recipient_read on public.notifications
  for select to authenticated using (recipient_id = (select auth.uid()));

-- Source rows are immutable events or controlled transitions. Keep the inbox
-- insert in the source transaction and never copy message or review text.
create function ajerni_internal.notify_offer_event()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  event_kind text := case new.intent->>'action'
    when 'create' then 'offer_received'
    when 'counter' then 'offer_countered'
    when 'accept' then 'offer_accepted'
    when 'reject' then 'offer_rejected'
    when 'withdraw' then 'offer_withdrawn'
  end;
begin
  if event_kind is not null then
    insert into public.notifications (recipient_id, event_key, kind, resource_id)
    select case when new.actor_id = bidder_id then lessor_id else bidder_id end,
      'offer:' || new.actor_id::text || ':' || new.request_id::text, event_kind, new.offer_id
    from public.rental_offers where id = new.offer_id and new.actor_id in (bidder_id, lessor_id)
    on conflict (event_key) do nothing;
  end if;
  return new;
end;
$$;

create function ajerni_internal.notify_listing_message()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.notifications (recipient_id, event_key, kind, resource_id)
  select case when new.sender_id = inquirer_id then owner_id else inquirer_id end,
    'message:' || new.id::text, 'message_received', new.conversation_id
  from public.listing_conversations where id = new.conversation_id and new.sender_id in (inquirer_id, owner_id)
  on conflict (event_key) do nothing;
  return new;
end;
$$;

create function ajerni_internal.notify_viewing_event()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if old.status is not distinct from new.status then return new; end if;
  end if;
  if new.changed_by in (new.owner_id, new.inquirer_id) then
    insert into public.notifications (recipient_id, event_key, kind, resource_id)
    values (case when new.changed_by = new.owner_id then new.inquirer_id else new.owner_id end,
      'viewing:' || new.id::text || ':' || new.status, 'viewing_' || new.status, new.id)
    on conflict (event_key) do nothing;
  end if;
  return new;
end;
$$;

create function ajerni_internal.notify_contract_review()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.notifications (recipient_id, event_key, kind, resource_id)
  select case when new.reviewer_id = c.lessor_id then c.tenant_id else c.lessor_id end,
    'contract-review:' || new.id::text, 'contract_version_reviewed', c.id
  from public.contract_versions v join public.contracts c on c.id = v.contract_id
  where v.id = new.version_id and new.reviewer_id in (c.lessor_id, c.tenant_id)
  on conflict (event_key) do nothing;
  return new;
end;
$$;

revoke all on function ajerni_internal.notify_offer_event(),
  ajerni_internal.notify_listing_message(), ajerni_internal.notify_viewing_event(),
  ajerni_internal.notify_contract_review() from public, anon, authenticated;

create trigger inbox_offer_event after insert on public.offer_events
  for each row execute function ajerni_internal.notify_offer_event();
create trigger inbox_listing_message after insert on public.listing_messages
  for each row execute function ajerni_internal.notify_listing_message();
create trigger inbox_viewing_event after insert or update of status on public.viewing_appointments
  for each row execute function ajerni_internal.notify_viewing_event();
create trigger inbox_contract_review after insert on public.contract_version_reviews
  for each row execute function ajerni_internal.notify_contract_review();

create function public.read_notification(p_id uuid)
returns timestamptz language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  acknowledgement timestamptz;
begin
  update public.notifications set read_at = now()
  where id = p_id and recipient_id = actor and read_at is null
  returning read_at into acknowledgement;
  if found then return acknowledgement; end if;

  select read_at into acknowledgement from public.notifications where id = p_id and recipient_id = actor;
  if not found then raise exception 'Notification not found' using errcode = 'P0002'; end if;
  return acknowledgement;
end;
$$;

revoke all on function public.read_notification(uuid) from public, anon, authenticated;
grant execute on function public.read_notification(uuid) to authenticated;

commit;
