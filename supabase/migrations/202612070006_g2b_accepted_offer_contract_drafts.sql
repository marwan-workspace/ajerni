begin;

alter table public.contracts
  alter column total_agreed_price drop not null,
  add column monthly_rent numeric(12,2) check (monthly_rent > 0),
  add column accepted_offer_revision integer,
  add constraint contracts_accepted_offer_revision_fk
    foreign key (offer_id, accepted_offer_revision) references public.offer_revisions(offer_id, revision),
  add constraint contracts_agreed_pricing check (
    total_agreed_price is not null
    or (agreement_type = 'rent' and monthly_rent is not null
      and offer_id is not null and accepted_offer_revision is not null)
  );

create table public.contract_versions (
  id uuid primary key default gen_random_uuid(),
  contract_id uuid not null references public.contracts(id) on delete restrict,
  version_no integer not null check (version_no > 0),
  source_offer_id uuid not null,
  source_offer_revision integer not null,
  monthly_rent numeric(12,2) not null check (monthly_rent > 0),
  start_date date not null,
  end_date date check (end_date > start_date),
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (contract_id, version_no),
  foreign key (source_offer_id, source_offer_revision) references public.offer_revisions(offer_id, revision)
);

create index contracts_lessor_idx on public.contracts(lessor_id, id);
create index contracts_tenant_page_idx on public.contracts(tenant_id, id);

alter table public.contract_versions enable row level security;
revoke all on public.contracts, public.contract_versions from public, anon, authenticated;
grant select (id, property_id, lessor_id, tenant_id, offer_id, agreement_type,
  monthly_rent, accepted_offer_revision, start_date, end_date, status, created_at, updated_at)
  on public.contracts to authenticated;
grant select on public.contract_versions to authenticated;

create policy contracts_participants on public.contracts
for select to authenticated using ((select auth.uid()) in (lessor_id, tenant_id));

create policy contract_versions_participants on public.contract_versions
for select to authenticated using (exists (
  select 1 from public.contracts where id = contract_id
));

create function public.draft_contract_from_offer(p_offer_id uuid)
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

  select * into draft from public.contracts where offer_id = p_offer_id;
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

revoke all on function public.draft_contract_from_offer(uuid) from public, anon, authenticated;
grant execute on function public.draft_contract_from_offer(uuid) to authenticated;

commit;
