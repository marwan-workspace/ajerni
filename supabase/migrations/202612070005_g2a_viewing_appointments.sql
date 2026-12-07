begin;

create schema if not exists extensions;
create extension if not exists btree_gist with schema extensions;
set local search_path = public, extensions, pg_catalog;

create table public.viewing_appointments (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.listing_conversations(id) on delete restrict,
  request_id uuid not null,
  inquirer_id uuid not null references public.profiles(id) on delete restrict,
  owner_id uuid not null references public.profiles(id) on delete restrict,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  duration_minutes smallint not null check (duration_minutes between 15 and 120),
  status text not null default 'requested' check (status in ('requested', 'confirmed', 'declined', 'cancelled')),
  changed_by uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (inquirer_id, request_id),
  check (ends_at = starts_at + make_interval(mins => duration_minutes)),
  constraint viewing_owner_confirmed_no_overlap exclude using gist (
    owner_id with =, tstzrange(starts_at, ends_at, '[)') with &&
  ) where (status = 'confirmed')
);

create index viewing_appointments_conversation_idx on public.viewing_appointments(conversation_id, id);

alter table public.viewing_appointments enable row level security;
revoke all on public.viewing_appointments from public, anon, authenticated;
grant select (id, conversation_id, inquirer_id, owner_id, starts_at, duration_minutes, status,
  changed_by, created_at, updated_at) on public.viewing_appointments to authenticated;
create policy viewing_appointments_participants on public.viewing_appointments
  for select to authenticated using ((select auth.uid()) in (inquirer_id, owner_id));

create function public.request_listing_viewing(
  p_conversation_id uuid, p_request_id uuid, p_starts_at timestamptz, p_duration_minutes smallint
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  thread public.listing_conversations%rowtype;
  saved public.viewing_appointments%rowtype;
begin
  select * into thread from public.listing_conversations
    where id = p_conversation_id and actor in (inquirer_id, owner_id);
  if not found then raise exception 'Conversation not found' using errcode = 'P0002'; end if;
  if actor <> thread.inquirer_id then
    raise exception 'Only the inquirer can request a viewing' using errcode = '42501';
  end if;
  if p_request_id is null or p_starts_at is null or not isfinite(p_starts_at)
     or p_duration_minutes is null or p_duration_minutes not between 15 and 120 then
    raise exception 'Invalid viewing request' using errcode = '23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('viewing-request:' || actor::text || ':' || p_request_id::text, 0));
  select * into saved from public.viewing_appointments where inquirer_id = actor and request_id = p_request_id;
  if found then
    if saved.conversation_id <> p_conversation_id or saved.starts_at <> p_starts_at
       or saved.duration_minutes <> p_duration_minutes then
      raise exception 'Request key already used';
    end if;
    return saved.id;
  end if;
  if p_starts_at <= now() then raise exception 'Viewing must be in the future' using errcode = '23514'; end if;
  insert into public.viewing_appointments (conversation_id, request_id, inquirer_id, owner_id,
    starts_at, ends_at, duration_minutes, changed_by)
  values (thread.id, p_request_id, actor, thread.owner_id, p_starts_at,
    p_starts_at + make_interval(mins => p_duration_minutes), p_duration_minutes, actor)
  returning * into saved;
  return saved.id;
end;
$$;

create function public.decide_listing_viewing(p_id uuid, p_action text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  target public.viewing_appointments%rowtype;
  desired text;
begin
  select * into target from public.viewing_appointments
    where id = p_id and actor in (inquirer_id, owner_id) for update;
  if not found then raise exception 'Viewing not found' using errcode = 'P0002'; end if;
  if p_action in ('confirm', 'decline') and actor <> target.owner_id then
    raise exception 'Only the owner can respond' using errcode = '42501';
  end if;
  desired := case p_action when 'confirm' then 'confirmed' when 'decline' then 'declined' when 'cancel' then 'cancelled' end;
  if desired is null then raise exception 'Invalid viewing action' using errcode = '23514'; end if;
  if target.status = desired then return target.id; end if;
  if (desired = 'cancelled' and target.status not in ('requested', 'confirmed'))
     or (desired <> 'cancelled' and target.status <> 'requested') or target.starts_at <= now() then
    raise exception 'Viewing state changed';
  end if;
  -- The exclusion constraint serializes overlapping confirms even for
  -- separate appointment rows and transactions.
  update public.viewing_appointments set status = desired, changed_by = actor, updated_at = now()
    where id = target.id;
  return target.id;
end;
$$;

revoke all on function public.request_listing_viewing(uuid, uuid, timestamptz, smallint) from public, anon, authenticated;
revoke all on function public.decide_listing_viewing(uuid, text) from public, anon, authenticated;
grant execute on function public.request_listing_viewing(uuid, uuid, timestamptz, smallint) to authenticated;
grant execute on function public.decide_listing_viewing(uuid, text) to authenticated;

commit;
