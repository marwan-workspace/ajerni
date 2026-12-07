begin;

create table public.rent_charges (
  id uuid primary key default gen_random_uuid(),
  contract_id uuid not null references public.contracts(id) on delete restrict,
  created_by uuid not null references public.profiles(id) on delete restrict,
  request_key uuid not null,
  due_on date not null check (isfinite(due_on)),
  due_month date generated always as (make_date(extract(year from due_on)::integer,extract(month from due_on)::integer,1)) stored,
  amount_jod numeric(12,2) not null check (amount_jod > 0),
  created_at timestamptz not null default now(),
  unique (contract_id,due_month),
  unique (created_by,request_key)
);
create index rent_charges_contract_idx on public.rent_charges(contract_id,id);

create table public.rent_charge_events (
  id uuid primary key default gen_random_uuid(),
  charge_id uuid not null references public.rent_charges(id) on delete restrict,
  actor_id uuid not null references public.profiles(id) on delete restrict,
  request_key uuid not null,
  action text not null check (action in ('payment_simulated','reconciled')),
  created_at timestamptz not null default now(),
  unique (charge_id,action),
  unique (actor_id,request_key)
);

alter table public.rent_charges enable row level security;
alter table public.rent_charge_events enable row level security;
revoke all on public.rent_charges,public.rent_charge_events from public, anon, authenticated;
grant select (id,contract_id,created_by,due_on,amount_jod,created_at) on public.rent_charges to authenticated;
grant select (id,charge_id,actor_id,action,created_at) on public.rent_charge_events to authenticated;
create policy rent_charges_participants on public.rent_charges for select to authenticated
  using (exists(select 1 from public.contracts c where c.id=contract_id));
create policy rent_charge_events_participants on public.rent_charge_events for select to authenticated
  using (exists(select 1 from public.rent_charges r where r.id=charge_id));

create function public.create_rent_charge(p_contract uuid,p_key uuid,p_due_on date)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  agreement public.contracts%rowtype;
  prior public.rent_charges%rowtype;
  charge uuid;
begin
  if p_key is null or p_due_on is null or not isfinite(p_due_on)
     or p_due_on < date '0001-01-01' or p_due_on > date '9999-12-31' then
    raise exception 'Invalid rent charge' using errcode='23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('rent-charge:' || actor || ':' || p_key,0));
  select * into agreement from public.contracts where id=p_contract and lessor_id=actor for share;
  if not found then raise exception 'Contract not found' using errcode='P0002'; end if;

  select * into prior from public.rent_charges where created_by=actor and request_key=p_key;
  if found then
    if prior.contract_id <> p_contract or prior.due_on <> p_due_on then raise exception 'Rent charge key already used'; end if;
    return prior.id;
  end if;
  if agreement.status <> 'active' or agreement.agreement_type <> 'rent' or agreement.monthly_rent is null then
    raise exception 'An active rental with agreed monthly rent is required';
  end if;
  if p_due_on < agreement.start_date or p_due_on > agreement.end_date then
    raise exception 'Rent due date is outside the agreement' using errcode='23514';
  end if;

  insert into public.rent_charges(contract_id,created_by,request_key,due_on,amount_jod)
    values (agreement.id,actor,p_key,p_due_on,agreement.monthly_rent)
    on conflict(contract_id,due_month) do nothing returning id into charge;
  if charge is null then raise exception 'Rent charge already exists for this month'; end if;
  return charge;
end;
$$;

create function public.record_simulated_rent_event(p_id uuid,p_key uuid,p_action text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  prior public.rent_charge_events%rowtype;
begin
  if p_key is null or p_action is null or p_action not in ('payment_simulated','reconciled') then
    raise exception 'Invalid rent ledger action' using errcode='23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('rent-event:' || actor || ':' || p_key,0));
  perform 1 from public.rent_charges r join public.contracts c on c.id=r.contract_id where r.id=p_id
    and ((p_action='payment_simulated' and c.tenant_id=actor) or (p_action='reconciled' and c.lessor_id=actor)) for update of r;
  if not found then raise exception 'Rent charge not found' using errcode='P0002'; end if;

  select * into prior from public.rent_charge_events where actor_id=actor and request_key=p_key;
  if found then
    if prior.charge_id <> p_id or prior.action <> p_action then raise exception 'Rent event key already used'; end if;
    return;
  end if;
  if exists(select 1 from public.rent_charge_events where charge_id=p_id and action=p_action)
     or (p_action='reconciled' and not exists(select 1 from public.rent_charge_events where charge_id=p_id and action='payment_simulated')) then
    raise exception 'Rent charge state changed';
  end if;

  insert into public.rent_charge_events(charge_id,actor_id,request_key,action) values (p_id,actor,p_key,p_action);
end;
$$;

revoke all on function public.create_rent_charge(uuid,uuid,date),public.record_simulated_rent_event(uuid,uuid,text)
  from public, anon, authenticated;
grant execute on function public.create_rent_charge(uuid,uuid,date),public.record_simulated_rent_event(uuid,uuid,text)
  to authenticated;

commit;
