begin;

create table public.listing_conversations (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties(id) on delete restrict,
  inquirer_id uuid not null references public.profiles(id) on delete restrict,
  owner_id uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (property_id, inquirer_id, owner_id),
  check (inquirer_id <> owner_id)
);

create table public.listing_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.listing_conversations(id) on delete restrict,
  sender_id uuid not null references public.profiles(id) on delete restrict,
  request_id uuid not null,
  message_no bigint generated always as identity,
  message_cursor text generated always as (message_no::text) stored,
  body text not null check (length(body) <= 4000 and body ~ '[^[:space:]]'),
  created_at timestamptz not null default now(),
  unique (sender_id, request_id)
);

create index listing_conversations_inquirer_idx on public.listing_conversations(inquirer_id, id);
create index listing_conversations_owner_idx on public.listing_conversations(owner_id, id);
create index listing_messages_conversation_order_idx on public.listing_messages(conversation_id, message_no desc);

alter table public.listing_conversations enable row level security;
alter table public.listing_messages enable row level security;
revoke all on public.listing_conversations, public.listing_messages from public, anon, authenticated;
grant select on public.listing_conversations to authenticated;
grant select (id, conversation_id, sender_id, message_no, message_cursor, body, created_at)
  on public.listing_messages to authenticated;

create policy listing_conversations_participants on public.listing_conversations
  for select to authenticated using ((select auth.uid()) in (inquirer_id, owner_id));

create policy listing_messages_participants on public.listing_messages
  for select to authenticated using (exists (
    select 1 from public.listing_conversations where id = conversation_id
  ));

create function public.open_listing_conversation(p_property_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  listing public.properties%rowtype;
  thread_id uuid;
begin
  if actor is null or not exists (select 1 from public.profiles where id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;
  select * into listing from public.properties where id = p_property_id for share;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;

  select id into thread_id from public.listing_conversations
    where property_id = p_property_id and inquirer_id = actor and owner_id = listing.owner_id;
  if found then return thread_id; end if;

  if listing.status <> 'available' then
    raise exception 'Listing not found' using errcode = 'P0002';
  end if;
  if actor = listing.owner_id then
    raise exception 'Cannot contact yourself on a listing' using errcode = '42501';
  end if;

  insert into public.listing_conversations (property_id, inquirer_id, owner_id)
  values (p_property_id, actor, listing.owner_id)
  on conflict (property_id, inquirer_id, owner_id) do nothing returning id into thread_id;
  if not found then
    select id into strict thread_id from public.listing_conversations
      where property_id = p_property_id and inquirer_id = actor and owner_id = listing.owner_id;
  end if;
  return thread_id;
end;
$$;

create function public.send_listing_message(p_conversation_id uuid, p_request_id uuid, p_body text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  saved public.listing_messages%rowtype;
begin
  if actor is null or not exists (
    select 1 from public.listing_conversations
    where id = p_conversation_id and actor in (inquirer_id, owner_id)
  ) then
    raise exception 'Conversation not found' using errcode = 'P0002';
  end if;
  if p_request_id is null or p_body is null or length(p_body) > 4000 or p_body !~ '[^[:space:]]' then
    raise exception 'Invalid message' using errcode = '23514';
  end if;

  insert into public.listing_messages (conversation_id, sender_id, request_id, body)
  values (p_conversation_id, actor, p_request_id, p_body)
  on conflict (sender_id, request_id) do nothing returning * into saved;
  if not found then
    select * into strict saved from public.listing_messages
      where sender_id = actor and request_id = p_request_id;
    if saved.conversation_id <> p_conversation_id or saved.body <> p_body then
      raise exception 'Request key already used';
    end if;
  end if;
  return saved.id;
end;
$$;

revoke all on function public.open_listing_conversation(uuid) from public, anon, authenticated;
revoke all on function public.send_listing_message(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.open_listing_conversation(uuid) to authenticated;
grant execute on function public.send_listing_message(uuid, uuid, text) to authenticated;

commit;
