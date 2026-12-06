begin;

alter table public.rental_offers
  add column lessor_id uuid references public.profiles(id) on delete restrict,
  add column current_revision integer not null default 1 check (current_revision > 0),
  add column accepted_revision integer;

update public.rental_offers as offer
set lessor_id = property.owner_id,
    accepted_revision = case when offer.status = 'accepted' then 1 end
from public.properties as property
where property.id = offer.property_id;
alter table public.rental_offers alter column lessor_id set not null;

create table public.offer_revisions (
  offer_id uuid not null references public.rental_offers(id) on delete restrict,
  revision integer not null check (revision > 0),
  proposer_id uuid not null references public.profiles(id) on delete restrict,
  monthly_rent numeric(12,2) not null check (monthly_rent > 0),
  starts_on date not null,
  ends_on date check (ends_on > starts_on),
  notes text,
  created_at timestamptz not null default now(),
  primary key (offer_id, revision)
);

-- Preserve legacy terms without inferring counteroffer history that was never stored.
insert into public.offer_revisions
  (offer_id, revision, proposer_id, monthly_rent, starts_on, ends_on, notes, created_at)
select id, 1, bidder_id, offered_price, proposed_start_date, proposed_end_date,
       notes, created_at
from public.rental_offers;

alter table public.offer_revisions add constraint offer_revision_note_length
check (length(notes) <= 2000) not valid;

alter table public.rental_offers
  add constraint rental_offers_current_revision_fk
  foreign key (id, current_revision) references public.offer_revisions(offer_id, revision)
  deferrable initially deferred,
  add constraint rental_offers_accepted_revision_fk
  foreign key (id, accepted_revision) references public.offer_revisions(offer_id, revision),
  add constraint rental_offers_acceptance_consistent check (
    (status = 'accepted') = (accepted_revision is not null)
    and (accepted_revision is null or accepted_revision = current_revision)
  );

create table public.offer_events (
  actor_id uuid not null references public.profiles(id) on delete restrict,
  request_id uuid not null,
  offer_id uuid not null references public.rental_offers(id) on delete restrict,
  intent jsonb not null,
  result jsonb not null,
  created_at timestamptz not null default now(),
  primary key (actor_id, request_id)
);

create index rental_offers_lessor_idx on public.rental_offers(lessor_id, id);
create index rental_offers_bidder_idx on public.rental_offers(bidder_id, id);
create index offer_events_offer_idx on public.offer_events(offer_id, created_at);

alter table public.offer_revisions enable row level security;
alter table public.offer_events enable row level security;
revoke all on public.rental_offers, public.offer_revisions, public.offer_events
  from public, anon, authenticated;
grant select (id, property_id, bidder_id, lessor_id, status, current_revision, accepted_revision)
  on public.rental_offers to authenticated;
grant select on public.offer_revisions to authenticated;

create policy rental_offers_participants on public.rental_offers
for select to authenticated
using ((select auth.uid()) in (bidder_id, lessor_id));

create policy offer_revisions_participants on public.offer_revisions
for select to authenticated
using (exists (
  select 1 from public.rental_offers as offer where offer.id = offer_id
));

create function public.write_rental_offer(
  p_request_id uuid,
  p_action text,
  p_property_id uuid default null,
  p_offer_id uuid default null,
  p_expected_revision integer default null,
  p_monthly_rent text default null,
  p_starts_on date default null,
  p_ends_on date default null,
  p_notes text default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  listing public.properties%rowtype;
  offer public.rental_offers%rowtype;
  prior public.offer_events%rowtype;
  proposer uuid;
  intent_doc jsonb;
  result_doc jsonb;
  charge numeric(12,2);
begin
  if actor is null or not exists (select 1 from public.profiles where id = actor) then
    raise exception 'Profile required' using errcode = '42501';
  end if;
  if p_request_id is null or p_action is null
     or p_action not in ('create', 'counter', 'accept', 'reject', 'withdraw') then
    raise exception 'Invalid offer action' using errcode = '23514';
  end if;

  if p_action = 'create' then
    if p_property_id is null or p_offer_id is not null or p_expected_revision is not null then
      raise exception 'Property required for initial offer' using errcode = '23514';
    end if;
  elsif p_offer_id is null or p_property_id is not null
     or p_expected_revision is null or p_expected_revision < 1 then
    raise exception 'Offer revision required' using errcode = '23514';
  end if;

  if p_action in ('create', 'counter') then
    if p_monthly_rent is null or p_monthly_rent !~ '^(0|[1-9][0-9]{0,9})(\.[0-9]{1,2}0?)?$'
       or p_starts_on is null or p_ends_on <= p_starts_on or length(p_notes) > 2000 then
      raise exception 'Invalid rental terms' using errcode = '23514';
    end if;
    charge := p_monthly_rent::numeric(12,2);
    if charge <= 0 then raise exception 'Offer must be positive' using errcode = '23514'; end if;
  elsif p_monthly_rent is not null or p_starts_on is not null
     or p_ends_on is not null or p_notes is not null then
    raise exception 'This action does not accept terms' using errcode = '23514';
  end if;

  intent_doc := jsonb_build_object(
    'action', p_action, 'property', p_property_id, 'offer', p_offer_id,
    'version', p_expected_revision, 'rent', charge, 'start', p_starts_on,
    'end', p_ends_on, 'notes', p_notes
  );
  perform pg_advisory_xact_lock(hashtextextended(actor::text || ':' || p_request_id::text, 0));
  select * into prior from public.offer_events where actor_id = actor and request_id = p_request_id;
  if found then
    if prior.intent <> intent_doc then raise exception 'Request key already used'; end if;
    return prior.result;
  end if;

  if p_action = 'create' then
    select * into listing from public.properties where id = p_property_id
      and status = 'available' and listing_purpose in ('rent', 'both') for update;
    if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
    if listing.owner_id = actor then
      raise exception 'Owner cannot bid on own listing' using errcode = '42501';
    end if;
    insert into public.rental_offers
      (property_id, bidder_id, lessor_id, offered_price, proposed_start_date, proposed_end_date, notes)
    values (listing.id, actor, listing.owner_id, charge, p_starts_on, p_ends_on, p_notes)
    returning * into offer;
  else
    select * into offer from public.rental_offers
      where id = p_offer_id and actor in (bidder_id, lessor_id);
    if not found then raise exception 'Offer not found' using errcode = 'P0002'; end if;
    -- Every command locks the property before the offer. Competing offers
    -- on one property serialize at the same boundary.
    select * into listing from public.properties where id = offer.property_id for update;
    select * into offer from public.rental_offers where id = p_offer_id for update;
    if not found then raise exception 'Offer not found' using errcode = 'P0002'; end if;
    if offer.status not in ('pending', 'countered') or offer.current_revision <> p_expected_revision then
      raise exception 'Offer state or revision changed';
    end if;
    select proposer_id into strict proposer from public.offer_revisions
      where offer_id = offer.id and revision = offer.current_revision;
    if (p_action = 'withdraw' and actor <> offer.bidder_id)
       or (p_action <> 'withdraw' and actor = proposer) then
      raise exception 'Offer action is not available to this participant' using errcode = '42501';
    end if;
    if p_action in ('counter', 'accept')
       and (listing.status <> 'available' or listing.owner_id <> offer.lessor_id) then
      raise exception 'Listing no longer eligible for negotiation';
    end if;

    if p_action = 'counter' then
      update public.rental_offers set status = 'countered', current_revision = current_revision + 1,
        offered_price = charge, proposed_start_date = p_starts_on,
        proposed_end_date = p_ends_on, notes = p_notes, updated_at = now()
      where id = offer.id returning * into offer;
    elsif p_action = 'accept' then
      update public.rental_offers set status = 'accepted', accepted_revision = current_revision,
        updated_at = now()
      where id = offer.id returning * into offer;
      update public.properties set status = 'reserved', updated_at = now() where id = listing.id;
    else
      update public.rental_offers
      set status = case when p_action = 'withdraw' then 'cancelled'::public.offer_status
                        else 'rejected'::public.offer_status end,
          updated_at = now()
      where id = offer.id returning * into offer;
    end if;
  end if;

  if p_action in ('create', 'counter') then
    insert into public.offer_revisions
      (offer_id, revision, proposer_id, monthly_rent, starts_on, ends_on, notes)
    values (offer.id, offer.current_revision, actor, charge, p_starts_on, p_ends_on, p_notes);
  end if;

  result_doc := jsonb_build_object(
    'id', offer.id, 'status', offer.status, 'revision', offer.current_revision,
    'acceptedRevision', offer.accepted_revision
  );
  insert into public.offer_events (actor_id, request_id, offer_id, intent, result)
  values (actor, p_request_id, offer.id, intent_doc, result_doc);
  return result_doc;
end;
$$;

revoke all on function public.write_rental_offer(uuid, text, uuid, uuid, integer, text, date, date, text)
  from public, anon, authenticated;
grant execute on function public.write_rental_offer(uuid, text, uuid, uuid, integer, text, date, date, text)
  to authenticated;

commit;
