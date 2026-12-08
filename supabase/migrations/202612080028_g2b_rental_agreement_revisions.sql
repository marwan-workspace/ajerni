begin;

alter table public.contract_versions
  add column previous_version_id uuid,
  add column author_request_id uuid,
  add constraint contract_versions_predecessor_pair unique (contract_id, id),
  add constraint contract_versions_predecessor_fk foreign key (contract_id, previous_version_id)
    references public.contract_versions(contract_id,id) on delete restrict,
  add constraint contract_versions_authoring_pair check (
    (previous_version_id is null) = (author_request_id is null)
  );
create unique index contract_versions_request_idx
  on public.contract_versions(contract_id,created_by,author_request_id) where author_request_id is not null;

create function public.propose_contract_version(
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
  rent numeric(12,2);
begin
  -- Use the same lock as record_contract_version_review.
  select * into draft from public.contracts
  where id = p_contract_id and actor in (lessor_id, tenant_id) for update;
  if not found then raise exception 'Contract not found' using errcode = 'P0002'; end if;

  if p_expected_version is null or p_request_id is null or p_monthly_rent is null
    or p_monthly_rent !~ '^(0|[1-9][0-9]{0,9})(\.[0-9]{1,2}0?)?$'
    or p_starts_on is null or not isfinite(p_starts_on)
    or (p_ends_on is not null and (not isfinite(p_ends_on) or p_ends_on <= p_starts_on)) then
    raise exception 'Invalid proposed terms' using errcode = '23514';
  end if;
  rent := p_monthly_rent::numeric(12,2);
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

revoke all on function public.propose_contract_version(uuid,uuid,uuid,text,date,date) from public, anon, authenticated;
grant execute on function public.propose_contract_version(uuid,uuid,uuid,text,date,date) to authenticated;

commit;
