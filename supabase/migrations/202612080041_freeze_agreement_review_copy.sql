begin;

create table public.contract_demo_review_copies (
  version_id uuid primary key references public.contract_versions(id) on delete cascade,
  frozen_at timestamptz not null default now(),
  snapshot_text text not null,
  sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$')
);
alter table public.contract_demo_review_copies enable row level security;
revoke all on public.contract_demo_review_copies from public, anon, authenticated, service_role;
grant select (version_id, frozen_at, sha256) on public.contract_demo_review_copies to authenticated;
create policy contract_demo_review_copies_participants on public.contract_demo_review_copies
  for select to authenticated using (exists (
    select 1 from public.contract_versions v
    join public.contracts c on c.id = v.contract_id
    where v.id = contract_demo_review_copies.version_id
      and (select auth.uid()) in (c.lessor_id, c.tenant_id)
  ));

create function ajerni_internal.freeze_agreement_review_copy()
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
    'monthlyRentJod', v.monthly_rent::text || '0',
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

revoke all on function ajerni_internal.freeze_agreement_review_copy() from public, anon, authenticated;
create trigger contract_version_reviews_freeze_copy
  after insert on public.contract_version_reviews for each row
  execute function ajerni_internal.freeze_agreement_review_copy();

commit;
