begin;

-- One initial agreement per accepted offer. Each subsequent agreement belongs
-- to exactly one proposal and retains the source offer's immutable revision.
alter table public.contracts
  add column renewal_request_id uuid unique references ajerni_internal.lease_renewal_requests(id) on delete restrict,
  drop constraint contracts_offer_id_key;
create unique index contracts_initial_offer_idx on public.contracts(offer_id)
  where renewal_request_id is null;
create index contracts_active_property_idx on public.contracts(property_id)
  where status = 'active';

create or replace function public.draft_contract_from_offer(p_offer_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  listing public.properties%rowtype;
  accepted_offer public.rental_offers%rowtype;
  terms public.offer_revisions%rowtype;
  draft public.contracts%rowtype;
begin
  select * into accepted_offer from public.rental_offers
  where id = p_offer_id and actor in (bidder_id, lessor_id);
  if not found then raise exception 'Offer not found' using errcode = 'P0002'; end if;

  -- Match the property-before-offer order in the negotiation command.
  select * into listing from public.properties where id = accepted_offer.property_id for share;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  select * into accepted_offer from public.rental_offers
    where id = p_offer_id and actor in (bidder_id, lessor_id) for update;
  if not found then raise exception 'Offer not found' using errcode = 'P0002'; end if;
  if accepted_offer.status <> 'accepted' or accepted_offer.accepted_revision is null then
    raise exception 'Only an accepted offer can start a contract draft';
  end if;

  select * into draft from public.contracts where offer_id = p_offer_id and renewal_request_id is null;
  if found then
    if draft.accepted_offer_revision is distinct from accepted_offer.accepted_revision
       or draft.tenant_id <> accepted_offer.bidder_id or draft.lessor_id <> accepted_offer.lessor_id
       or draft.property_id <> accepted_offer.property_id
       or not exists (select 1 from public.contract_versions where contract_id = draft.id and version_no = 1) then
      raise exception 'Existing contract needs reconciliation';
    end if;
    return draft.id;
  end if;

  if listing.status <> 'reserved' or listing.owner_id <> accepted_offer.lessor_id then
    raise exception 'The accepted offer needs an active reservation';
  end if;
  select * into strict terms from public.offer_revisions
    where offer_id = accepted_offer.id and revision = accepted_offer.accepted_revision;

  insert into public.contracts
    (property_id, lessor_id, tenant_id, offer_id, agreement_type, monthly_rent,
      accepted_offer_revision, start_date, end_date)
  values (listing.id, accepted_offer.lessor_id, accepted_offer.bidder_id,
    accepted_offer.id, 'rent', terms.monthly_rent, terms.revision, terms.starts_on, terms.ends_on)
  returning * into draft;

  insert into public.contract_versions
    (contract_id, version_no, source_offer_id, source_offer_revision,
      monthly_rent, start_date, end_date, created_by)
  values (draft.id, 1, accepted_offer.id, terms.revision,
    terms.monthly_rent, terms.starts_on, terms.ends_on, actor);
  return draft.id;
end;
$$;


create table ajerni_internal.demo_tenancy_activations (
  contract_id uuid primary key references public.contracts(id) on delete cascade,
  version_id uuid not null unique references public.contract_versions(id),
  actor_id uuid not null references public.profiles(id),
  activated_at timestamptz not null default clock_timestamp()
);
alter table ajerni_internal.demo_tenancy_activations enable row level security;
revoke all on ajerni_internal.demo_tenancy_activations from public, anon, authenticated, service_role;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'offer_received','offer_countered','offer_accepted','offer_rejected','offer_withdrawn',
  'message_received','viewing_requested','viewing_confirmed','viewing_declined',
  'viewing_cancelled','viewing_reminder','contract_version_reviewed','maintenance_requested',
  'maintenance_acknowledged','maintenance_scheduled','maintenance_completed','saved_search_match',
  'lease_expiry_reminder','demo_tenancy_active','demo_renewal_draft','renewal_proposed','renewal_responded'
));

create function ajerni_internal.notify_renewal_change()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  recipient uuid;
  event_kind text;
begin
  if tg_op = 'INSERT' then
    select case when c.lessor_id = new.proposer_id then c.tenant_id else c.lessor_id end
      into strict recipient from public.contracts c where c.id = new.contract_id;
    event_kind := 'renewal_proposed';
  else
    recipient := new.proposer_id;
    event_kind := 'renewal_responded';
  end if;
  insert into public.notifications(recipient_id, event_key, kind, resource_id)
  values (recipient, event_kind || ':' || new.id, event_kind, new.contract_id)
  on conflict (event_key) do nothing;
  return new;
end;
$$;
revoke all on function ajerni_internal.notify_renewal_change() from public, anon, authenticated, service_role;
create trigger notify_lease_renewal_change after insert or update of decision
  on ajerni_internal.lease_renewal_requests for each row execute function ajerni_internal.notify_renewal_change();

create function public.prepare_demo_renewal(p_contract uuid, p_proposal uuid, p_actor uuid)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  lease public.contracts%rowtype;
  proposal ajerni_internal.lease_renewal_requests%rowtype;
  next_id uuid;
begin
  select * into lease from public.contracts c
    where c.id = p_contract and p_actor in (c.lessor_id, c.tenant_id) for update;
  if not found then raise exception 'Lease not found' using errcode = 'P0002'; end if;
  select * into proposal from ajerni_internal.lease_renewal_requests
    where id = p_proposal and contract_id = p_contract and decision = 'agreed';
  if not found then raise exception 'Agreed proposal required'; end if;
  select id into next_id from public.contracts where renewal_request_id = proposal.id;
  if found then return next_id; end if;
  if lease.status <> 'active' or lease.agreement_type <> 'rent'
    or lease.end_date is distinct from proposal.base_end_date
    or lease.offer_id is null or lease.accepted_offer_revision is null
    or proposal.ends_on < (statement_timestamp() at time zone 'Asia/Amman')::date
  then raise exception 'Lease terms changed or the agreement lacks an accepted offer'; end if;

  insert into public.contracts(property_id, lessor_id, tenant_id, offer_id, agreement_type,
    monthly_rent, accepted_offer_revision, start_date, end_date, renewal_request_id)
  values (lease.property_id, lease.lessor_id, lease.tenant_id, lease.offer_id, 'rent',
    proposal.monthly_rent, lease.accepted_offer_revision, proposal.starts_on, proposal.ends_on, proposal.id)
  returning id into next_id;

  insert into public.contract_versions(contract_id, version_no, source_offer_id, source_offer_revision,
    monthly_rent, start_date, end_date, created_by)
  values(next_id, 1, lease.offer_id, lease.accepted_offer_revision, proposal.monthly_rent,
    proposal.starts_on, proposal.ends_on, p_actor);

  insert into public.notifications(recipient_id, event_key, kind, resource_id)
  values (case when p_actor = lease.lessor_id then lease.tenant_id else lease.lessor_id end,
    'demo-renewal:' || next_id, 'demo_renewal_draft', next_id);
  return next_id;
end;
$$;

create function public.activate_demo_tenancy(p_contract uuid, p_version uuid, p_actor uuid, p_sha256 text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  listing public.properties%rowtype;
  lease public.contracts%rowtype;
  terms public.contract_versions%rowtype;
  parent public.contracts%rowtype;
  today date := (statement_timestamp() at time zone 'Asia/Amman')::date;
begin
  -- Property first, as in mark_owned_property_rented. Every successor
  -- competes for the same row lock before testing occupancy.
  select p.* into listing from public.properties p join public.contracts c on c.property_id = p.id
    where c.id = p_contract and p_actor = c.lessor_id and p.owner_id = p_actor for update of p;
  if not found then raise exception 'Owner agreement not found' using errcode = 'P0002'; end if;
  select * into lease from public.contracts c
    where c.id = p_contract and c.lessor_id = p_actor and c.property_id = listing.id for update;
  if not found then raise exception 'Lease not found' using errcode = 'P0002'; end if;
  if exists (select 1 from ajerni_internal.demo_tenancy_activations a
    join public.contract_demo_review_copies r on r.version_id = a.version_id
    where a.contract_id = p_contract and a.version_id = p_version and a.actor_id = p_actor
      and r.sha256 = p_sha256) then return; end if;

  perform ajerni_internal.require_current_demo_signing_version(p_contract,p_version,p_actor,p_sha256);
  select * into strict terms from public.contract_versions where id = p_version;
  if terms.start_date > today or terms.end_date < today then
    raise exception 'Activation requires the current rental period';
  end if;
  -- PDF reservation requires both signatures. Verify their exact binding again.
  perform 1 from ajerni_internal.demo_agreement_documents d
    join ajerni_internal.demo_signature_events l on l.version_id = d.version_id
      and l.actor_id = lease.lessor_id and l.sha256 = p_sha256
    join ajerni_internal.demo_signature_events t on t.version_id = d.version_id
      and t.actor_id = lease.tenant_id and t.sha256 = p_sha256
    where d.version_id = p_version and d.issued_at is not null;
  if not found then raise exception 'Signed and issued agreement required'; end if;
  perform 1 from public.profiles where id = p_actor and role = 'lessor' and is_verified for share;
  if not found then raise exception 'Verified lessor required' using errcode = '42501'; end if;
  perform 1 from public.rental_offers o where o.id = lease.offer_id
    and o.id = terms.source_offer_id and o.accepted_revision = terms.source_offer_revision
    and o.accepted_revision = lease.accepted_offer_revision and o.status = 'accepted'
    and o.property_id = listing.id and o.lessor_id = p_actor and o.bidder_id = lease.tenant_id for share;
  if not found then raise exception 'Accepted offer changed'; end if;
  if lease.renewal_request_id is null then
    if listing.status <> 'reserved' then raise exception 'Reservation required'; end if;
  else
    select c.* into parent from public.contracts c join ajerni_internal.lease_renewal_requests r
      on r.contract_id = c.id where r.id = lease.renewal_request_id and r.decision = 'agreed'
      and c.end_date = r.base_end_date and c.offer_id = lease.offer_id
      and c.lessor_id = lease.lessor_id and c.tenant_id = lease.tenant_id
      and c.property_id = lease.property_id and c.status = 'active' for update of c;
    if not found or listing.status <> 'rented' or terms.start_date <= parent.end_date then
      raise exception 'Original tenancy changed or proposed dates overlap';
    end if;
    update public.contracts set status = 'completed', updated_at = clock_timestamp() where id = parent.id;
  end if;
  if exists (select 1 from public.contracts where property_id = listing.id and status = 'active') then
    raise exception 'Listing has another active tenancy';
  end if;

  update public.contracts set status = 'active', monthly_rent = terms.monthly_rent,
    start_date = terms.start_date, end_date = terms.end_date, updated_at = clock_timestamp()
    where id = lease.id;
  update public.properties set status = 'rented', updated_at = clock_timestamp() where id = listing.id;
  insert into ajerni_internal.demo_tenancy_activations(contract_id, version_id, actor_id)
    values (lease.id, terms.id, p_actor);
  insert into public.notifications(recipient_id, event_key, kind, resource_id)
    select participant, 'demo-active:' || lease.id || ':' || participant, 'demo_tenancy_active', lease.id
    from unnest(array[lease.lessor_id, lease.tenant_id]) participant;
end;
$$;

revoke all on function public.activate_demo_tenancy(uuid,uuid,uuid,text),
  public.prepare_demo_renewal(uuid,uuid,uuid) from public, anon, authenticated, service_role;
grant execute on function public.activate_demo_tenancy(uuid,uuid,uuid,text),
  public.prepare_demo_renewal(uuid,uuid,uuid) to service_role;

commit;
