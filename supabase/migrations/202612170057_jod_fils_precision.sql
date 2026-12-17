-- Preserve the original integral ranges. Check scale on unconstrained numeric
-- so direct writes cannot silently round a fraction of a fils before validation.
begin;
set local lock_timeout = '5s';

alter table public.properties
  alter column rental_price_monthly type numeric,
  alter column sale_price type numeric,
  alter column security_deposit type numeric,
  add constraint properties_rent_fils check (rental_price_monthly < 10000000000 and scale(rental_price_monthly) <= 3),
  add constraint properties_sale_fils check (sale_price < 1000000000000 and scale(sale_price) <= 3),
  add constraint properties_deposit_fils check (security_deposit < 10000000000 and scale(security_deposit) <= 3);

alter table public.saved_searches
  drop constraint saved_searches_min_price_jod_check,
  drop constraint saved_searches_max_price_jod_check,
  add constraint saved_searches_min_price_jod_check check (
    min_price_jod >= 0 and min_price_jod < 1000000000000 and scale(min_price_jod) <= 3),
  add constraint saved_searches_max_price_jod_check check (
    max_price_jod >= 0 and max_price_jod < 1000000000000 and scale(max_price_jod) <= 3);

alter table public.rental_offers
  alter column offered_price type numeric,
  add constraint rental_offers_price_fils check (offered_price < 10000000000 and scale(offered_price) <= 3);
alter table public.offer_revisions
  alter column monthly_rent type numeric,
  add constraint offer_revisions_rent_fils check (monthly_rent < 10000000000 and scale(monthly_rent) <= 3);
alter table public.contracts
  alter column total_agreed_price type numeric,
  alter column monthly_rent type numeric,
  add constraint contracts_total_fils check (total_agreed_price < 1000000000000 and scale(total_agreed_price) <= 3),
  add constraint contracts_rent_fils check (monthly_rent < 10000000000 and scale(monthly_rent) <= 3);
alter table public.contract_versions
  alter column monthly_rent type numeric,
  add constraint contract_versions_rent_fils check (monthly_rent < 10000000000 and scale(monthly_rent) <= 3);
alter table ajerni_internal.lease_renewal_requests
  alter column monthly_rent type numeric,
  add constraint lease_renewal_rent_fils check (monthly_rent < 10000000000 and scale(monthly_rent) <= 3);
alter table public.rent_charges
  alter column amount_jod type numeric,
  add constraint rent_charges_amount_fils check (amount_jod < 10000000000 and scale(amount_jod) <= 3);

-- Replace in place to preserve function ownership, grants and existing triggers.
-- Frozen copies and documents are immutable. Only new approvals use this formatter.

create or replace function public.write_rental_offer(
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
  charge numeric(13,3);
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
    if p_monthly_rent is null or p_monthly_rent !~ '^(0|[1-9][0-9]{0,9})(\.[0-9]{1,3})?$'
       or p_starts_on is null or p_ends_on <= p_starts_on or length(p_notes) > 2000 then
      raise exception 'Invalid rental terms' using errcode = '23514';
    end if;
    charge := p_monthly_rent::numeric(13,3);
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

create or replace function public.propose_contract_version(
  p_contract_id uuid,
  p_expected_version uuid,
  p_request_id uuid,
  p_monthly_rent text,
  p_starts_on date,
  p_ends_on date
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  draft public.contracts%rowtype;
  previous public.contract_versions%rowtype;
  proposed public.contract_versions%rowtype;
  rent numeric(13,3);
begin
  -- Use the same lock as record_contract_version_review.
  select * into draft from public.contracts
  where id = p_contract_id and actor in (lessor_id, tenant_id) for update;
  if not found then raise exception 'Contract not found' using errcode = 'P0002'; end if;

  if p_expected_version is null or p_request_id is null or p_monthly_rent is null
    or p_monthly_rent !~ '^(0|[1-9][0-9]{0,9})(\.[0-9]{1,3})?$'
    or p_starts_on is null or not isfinite(p_starts_on)
    or (p_ends_on is not null and (not isfinite(p_ends_on) or p_ends_on <= p_starts_on)) then
    raise exception 'Invalid proposed terms' using errcode = '23514';
  end if;
  rent := p_monthly_rent::numeric(13,3);
  if rent <= 0 then raise exception 'Monthly rent must be positive' using errcode = '23514'; end if;

  select * into proposed from public.contract_versions where contract_id = draft.id
    and created_by = actor and author_request_id = p_request_id;
  if found then
    if proposed.previous_version_id is distinct from p_expected_version or proposed.monthly_rent <> rent
      or proposed.start_date <> p_starts_on or proposed.end_date is distinct from p_ends_on then
      raise exception 'Revision request key was already used with different terms';
    end if;
    return proposed.id;
  end if;

  if draft.status <> 'draft' or draft.agreement_type <> 'rent' or draft.offer_id is null then
    raise exception 'Contract is closed to draft revisions';
  end if;
  select * into previous from public.contract_versions
    where contract_id = draft.id order by version_no desc limit 1;
  if not found or previous.id is distinct from p_expected_version then
    raise exception 'The draft version changed';
  end if;
  if previous.monthly_rent = rent and previous.start_date = p_starts_on and previous.end_date is not distinct from p_ends_on then
    raise exception 'Change at least one term' using errcode = '23514';
  end if;

  insert into public.contract_versions (
    contract_id,version_no,source_offer_id,source_offer_revision,monthly_rent,start_date,end_date,
    created_by,previous_version_id,author_request_id
  ) values (
    draft.id,previous.version_no+1,previous.source_offer_id,previous.source_offer_revision,
    rent,p_starts_on,p_ends_on,actor,previous.id,p_request_id
  ) returning * into proposed;
  return proposed.id;
end;
$$;

create or replace function ajerni_internal.freeze_agreement_review_copy()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  snapshot text;
begin
  if new.decision <> 'approved' then return new; end if;

  -- The review command holds the same contract lock as version authoring.
  select jsonb_build_object(
    'format', 'ajerni-residential-demo-review-v1',
    'versionId', v.id,
    'version', v.version_no,
    'contractId', c.id,
    'propertyId', c.property_id,
    'lessorId', c.lessor_id,
    'tenantId', c.tenant_id,
    'sourceOfferId', v.source_offer_id,
    'sourceOfferRevision', v.source_offer_revision,
    'monthlyRentJod', v.monthly_rent::numeric(13,3)::text,
    'startsOn', v.start_date,
    'endsOn', v.end_date,
    'agreementPreview', v.agreement_preview
  )::text into snapshot
  from public.contract_versions v
  join public.contracts c on c.id = v.contract_id
  where v.id = new.version_id and c.agreement_type = 'rent' and c.status = 'draft'
    and v.agreement_preview is not null
    and not exists (
      select 1 from public.contract_versions newer
      where newer.contract_id = v.contract_id and newer.version_no > v.version_no
    )
    and exists (
      select 1 from public.contract_version_reviews r
      where r.version_id = v.id and r.reviewer_id = c.lessor_id and r.decision = 'approved'
    )
    and exists (
      select 1 from public.contract_version_reviews r
      where r.version_id = v.id and r.reviewer_id = c.tenant_id and r.decision = 'approved'
    );
  if not found then return new; end if;

  insert into public.contract_demo_review_copies (version_id, snapshot_text, sha256)
  values (new.version_id, snapshot, encode(sha256(convert_to(snapshot, 'UTF8')), 'hex'))
  on conflict (version_id) do nothing;
  return new;
end;
$$;

create or replace function ajerni_internal.renewal_json(r ajerni_internal.lease_renewal_requests)
returns jsonb language sql stable set search_path = ''
as $$
  select jsonb_build_object('id', r.id, 'proposedBy', r.proposer_id,
    'startsOn', r.starts_on, 'endsOn', r.ends_on, 'monthlyRentJod', r.monthly_rent::numeric(13,3)::text,
    'status', coalesce(r.decision, 'pending'))
$$;

create or replace function public.propose_lease_renewal(
  p_contract uuid, p_request uuid, p_expected_end date, p_starts_on date, p_ends_on date, p_rent text
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  lease public.contracts%rowtype;
  renewal ajerni_internal.lease_renewal_requests%rowtype;
begin
  select * into lease from public.contracts c
  where c.id = p_contract and actor in (c.lessor_id, c.tenant_id) for update;
  if not found then raise exception 'Lease not found' using errcode = 'P0002'; end if;
  if p_request is null or p_expected_end is null or p_starts_on is null or p_ends_on is null
     or p_starts_on <= p_expected_end or p_ends_on <= p_starts_on or p_ends_on > date '9999-12-31'
     or p_rent is null or p_rent !~ '^(0|[1-9][0-9]{0,9})([.][0-9]{1,3})?$'
  then raise exception 'Invalid renewal terms' using errcode = '23514'; end if;
  if p_rent::numeric <= 0 then raise exception 'Invalid renewal rent' using errcode = '23514'; end if;

  select * into renewal from ajerni_internal.lease_renewal_requests
  where contract_id = p_contract and proposer_id = actor and request_id = p_request;
  if found then
    if (renewal.base_end_date, renewal.starts_on, renewal.ends_on, renewal.monthly_rent)
       is distinct from (p_expected_end, p_starts_on, p_ends_on, p_rent::numeric)
    then raise exception 'Renewal request already used'; end if;
    return renewal.id;
  end if;

  if not ajerni_internal.renewal_window(lease) or lease.end_date is distinct from p_expected_end
    or exists (select 1 from ajerni_internal.lease_renewal_requests
      where contract_id = p_contract and base_end_date = p_expected_end and decision is distinct from 'declined')
  then raise exception 'Lease or proposal changed'; end if;

  insert into ajerni_internal.lease_renewal_requests(
    contract_id, request_id, proposer_id, base_end_date, starts_on, ends_on, monthly_rent
  ) values (p_contract, p_request, actor, p_expected_end, p_starts_on, p_ends_on, p_rent::numeric)
  returning * into renewal;
  return renewal.id;
end;
$$;

commit;
