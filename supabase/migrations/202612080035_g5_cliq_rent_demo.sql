begin;

alter table public.rent_charge_events add column payment_method text;
update public.rent_charge_events set payment_method='manual_demo' where action='payment_simulated';
alter table public.rent_charge_events add constraint rent_charge_event_payment_method_check
  check (payment_method in ('manual_demo','cliq_demo') and action='payment_simulated'
    or payment_method is null and action='reconciled');
alter table public.rent_charge_events add constraint rent_charge_event_payment_method_required
  check ((action='payment_simulated') = (payment_method is not null));
grant select (payment_method) on public.rent_charge_events to authenticated;

create function ajerni_internal.record_rent_demo_event(p_id uuid,p_key uuid,p_action text,p_method text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  prior public.rent_charge_events%rowtype;
  agreement_status public.contract_status;
begin
  if p_key is null or p_action is null or p_action not in ('payment_simulated','reconciled')
    or (p_action='payment_simulated' and (p_method is null or p_method not in ('manual_demo','cliq_demo')))
    or (p_action='reconciled' and p_method is not null) then
    raise exception 'Invalid rent ledger action' using errcode='23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('rent-event:' || actor || ':' || p_key,0));
  select c.status into agreement_status from public.rent_charges r
    join public.contracts c on c.id=r.contract_id where r.id=p_id
    and ((p_action='payment_simulated' and c.tenant_id=actor) or (p_action='reconciled' and c.lessor_id=actor))
    for share of c;
  if not found then raise exception 'Rent charge not found' using errcode='P0002'; end if;
  perform 1 from public.rent_charges r where r.id=p_id for update;
  if not found then raise exception 'Rent charge not found' using errcode='P0002'; end if;

  select * into prior from public.rent_charge_events where actor_id=actor and request_key=p_key;
  if found then
    if prior.charge_id <> p_id or prior.action <> p_action or prior.payment_method is distinct from p_method then raise exception 'Rent event key already used'; end if;
    return;
  end if;
  if p_action='payment_simulated' and agreement_status<>'active' then
    raise exception 'Rental is not active';
  end if;
  if exists(select 1 from public.rent_charge_events where charge_id=p_id and action=p_action)
     or (p_action='reconciled' and not exists(select 1 from public.rent_charge_events where charge_id=p_id and action='payment_simulated')) then
    raise exception 'Rent charge state changed';
  end if;

  insert into public.rent_charge_events(charge_id,actor_id,request_key,action,payment_method) values (p_id,actor,p_key,p_action,p_method);
end;
$$;

create or replace function public.record_simulated_rent_event(p_id uuid,p_key uuid,p_action text)
returns void language sql security definer set search_path = ''
as $$
  select ajerni_internal.record_rent_demo_event(
    p_id,p_key,p_action,case when p_action='payment_simulated' then 'manual_demo' end);
$$;

create function public.record_cliq_demo_payment(p_id uuid,p_key uuid)
returns void language sql security definer set search_path = ''
as $$
  select ajerni_internal.record_rent_demo_event(p_id,p_key,'payment_simulated','cliq_demo');
$$;

revoke all on function ajerni_internal.record_rent_demo_event(uuid,uuid,text,text),
  public.record_cliq_demo_payment(uuid,uuid) from public,anon,authenticated;
grant execute on function public.record_cliq_demo_payment(uuid,uuid) to authenticated;

commit;
