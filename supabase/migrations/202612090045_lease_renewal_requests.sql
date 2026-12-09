begin;

create table ajerni_internal.lease_renewal_requests (
  id uuid primary key default gen_random_uuid(),
  contract_id uuid not null references public.contracts(id) on delete cascade,
  request_id uuid not null,
  proposer_id uuid not null references public.profiles(id) on delete restrict,
  base_end_date date not null,
  starts_on date not null check (starts_on > base_end_date),
  ends_on date not null check (ends_on > starts_on),
  monthly_rent numeric(12,2) not null check (monthly_rent > 0),
  created_at timestamptz not null default clock_timestamp(),
  decision text check (decision in ('agreed','declined')),
  responded_at timestamptz,
  check ((decision is null) = (responded_at is null)),
  unique (contract_id, proposer_id, request_id)
);

alter table ajerni_internal.lease_renewal_requests enable row level security;
revoke all on ajerni_internal.lease_renewal_requests from public, anon, authenticated, service_role;

create unique index lease_renewal_one_open_per_date
 on ajerni_internal.lease_renewal_requests (contract_id, base_end_date)
 where decision is distinct from 'declined';

create function ajerni_internal.renewal_window(c public.contracts)
returns boolean language sql stable set search_path = ''
as $$
  select coalesce(
    c.status = 'active' and c.agreement_type = 'rent'
    and c.start_date <= (statement_timestamp() at time zone 'Asia/Amman')::date
    and c.end_date >= (statement_timestamp() at time zone 'Asia/Amman')::date
    and c.end_date < date '9999-12-30', false
  )
$$;

create function ajerni_internal.renewal_json(r ajerni_internal.lease_renewal_requests)
returns jsonb language sql stable set search_path = ''
as $$
  select jsonb_build_object('id', r.id, 'proposedBy', r.proposer_id,
    'startsOn', r.starts_on, 'endsOn', r.ends_on, 'monthlyRentJod', r.monthly_rent::text,
    'status', coalesce(r.decision, 'pending'))
$$;

create function public.read_lease_renewal(p_contract uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  lease public.contracts%rowtype;
  renewal ajerni_internal.lease_renewal_requests%rowtype;
  within_window boolean;
begin
  select * into lease from public.contracts c
  where c.id = p_contract and auth.uid() in (c.lessor_id, c.tenant_id);
  if not found then raise exception 'Lease not found' using errcode = 'P0002'; end if;
  select * into renewal from ajerni_internal.lease_renewal_requests
  where contract_id = p_contract and base_end_date = lease.end_date
  order by created_at desc, id desc limit 1;
  within_window := ajerni_internal.renewal_window(lease);
  return jsonb_build_object(
    'canPropose', within_window and (renewal.id is null or renewal.decision = 'declined'),
    'canRespond', within_window and coalesce(renewal.id is not null and renewal.decision is null
      and renewal.proposer_id <> auth.uid(), false),
    'proposal', case when renewal.id is not null then ajerni_internal.renewal_json(renewal) end
  );
end;
$$;

create function public.propose_lease_renewal(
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
     or p_rent is null or p_rent !~ '^(0|[1-9][0-9]{0,9})([.][0-9]{1,2}0?)?$'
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

create function public.respond_to_lease_renewal(p_contract uuid, p_proposal uuid, p_decision text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  lease public.contracts%rowtype;
  renewal ajerni_internal.lease_renewal_requests%rowtype;
begin
  select * into lease from public.contracts c
  where c.id = p_contract and actor in (c.lessor_id, c.tenant_id) for update;
  if not found then raise exception 'Lease not found' using errcode = 'P0002'; end if;
  if p_decision is null or p_decision not in ('agreed','declined')
  then raise exception 'Invalid response' using errcode = '23514'; end if;

  select * into renewal from ajerni_internal.lease_renewal_requests
  where id = p_proposal and contract_id = p_contract;
  if not found then raise exception 'Proposal not found' using errcode = 'P0002'; end if;
  if actor = renewal.proposer_id
  then raise exception 'Only the counterpart may respond' using errcode = '42501'; end if;
  if renewal.decision = p_decision then return; end if;
  if renewal.decision is not null or not ajerni_internal.renewal_window(lease)
     or lease.end_date is distinct from renewal.base_end_date
  then raise exception 'Lease or proposal changed'; end if;

  update ajerni_internal.lease_renewal_requests
  set decision = p_decision, responded_at = clock_timestamp() where id = renewal.id;
end;
$$;

revoke all on function ajerni_internal.renewal_window(public.contracts),
  ajerni_internal.renewal_json(ajerni_internal.lease_renewal_requests) from public, anon, authenticated;
revoke all on function public.read_lease_renewal(uuid),
  public.propose_lease_renewal(uuid,uuid,date,date,date,text),
  public.respond_to_lease_renewal(uuid,uuid,text) from public, anon, authenticated;
grant execute on function public.read_lease_renewal(uuid),
  public.propose_lease_renewal(uuid,uuid,date,date,date,text),
  public.respond_to_lease_renewal(uuid,uuid,text) to authenticated;

commit;
