begin;

create index listing_messages_sender_created_idx on public.listing_messages (sender_id, created_at desc);

create or replace function public.send_listing_message(p_conversation_id uuid, p_request_id uuid, p_body text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  saved public.listing_messages%rowtype;
  accepted_at timestamptz;
  message_id uuid;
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

  -- Serialize a sender across all conversations before checking retries and the rate window.
  perform pg_advisory_xact_lock(hashtextextended('listing-message-rate:' || actor::text, 0));

  select * into saved from public.listing_messages where sender_id = actor and request_id = p_request_id;
  if found then
    if saved.conversation_id <> p_conversation_id or saved.body <> p_body then
      raise exception 'Request key already used';
    end if;
    return saved.id;
  end if;

  accepted_at := clock_timestamp();
  if exists (
    select 1 from public.listing_messages
    where sender_id = actor and created_at > accepted_at - interval '1 minute'
    order by created_at desc offset 29 limit 1
  ) then
    raise exception 'Message rate limit reached' using errcode = 'PT429';
  end if;

  insert into public.listing_messages (conversation_id, sender_id, request_id, body, created_at)
  values (p_conversation_id, actor, p_request_id, p_body, accepted_at)
  returning id into message_id;
  return message_id;
end;
$$;

commit;
