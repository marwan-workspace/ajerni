begin;

create table ajerni_internal.simulated_deposit_events (
  id uuid primary key default gen_random_uuid(),
  contract_id uuid not null references public.contracts(id) on delete restrict,
  sequence integer not null check (sequence > 0),
  actor_id uuid not null references public.profiles(id) on delete restrict,
  request_key uuid not null,
  action text not null check (action in (
    'propose_hold','confirm_hold','dispute_hold',
    'propose_settlement','confirm_settlement','dispute_settlement'
  )),
  expected_event_id uuid references ajerni_internal.simulated_deposit_events(id),
  state text not null check (state in (
    'hold_pending','held','hold_disputed','settlement_pending',
    'returned','deducted','settlement_disputed'
  )),
  deposit_fils bigint not null check (deposit_fils between 1 and 9999999999999),
  return_fils bigint check (return_fils between 0 and deposit_fils),
  note text check (char_length(note) between 1 and 500),
  created_at timestamptz not null default statement_timestamp(),
  unique (contract_id,sequence),
  unique (actor_id,request_key)
);

alter table ajerni_internal.simulated_deposit_events enable row level security;
revoke all on ajerni_internal.simulated_deposit_events from public, anon, authenticated;

create function ajerni_internal.simulated_deposit_actions(
  p_status public.contract_status,p_lessor boolean,p_state text
)
returns text[] language sql immutable set search_path = ''
as $$
  select case
    when p_status = 'active' and p_lessor and p_state in ('empty','hold_disputed') then array['propose_hold']
    when p_status = 'active' and not p_lessor and p_state = 'hold_pending' then array['confirm_hold','dispute_hold']
    when p_status in ('active','completed') and p_lessor and p_state in ('held','settlement_disputed')
      then array['propose_settlement']
    when p_status in ('active','completed') and not p_lessor and p_state = 'settlement_pending'
      then array['confirm_settlement','dispute_settlement']
    else array[]::text[]
  end;
$$;

create function ajerni_internal.decimal_deposit_jod(p_fils bigint)
returns text language sql immutable strict set search_path = ''
as $$
  select (p_fils / 1000)::text || '.' || lpad((p_fils % 1000)::text,3,'0');
$$;

create function public.read_simulated_deposit(p_contract uuid,p_before integer default null)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  agreement public.contracts%rowtype;
  latest ajerni_internal.simulated_deposit_events%rowtype;
  history jsonb;
  next_before integer;
begin
  select * into agreement from public.contracts
    where id=p_contract and agreement_type='rent' and actor in (lessor_id,tenant_id);
  if not found then raise exception 'Rental not found' using errcode='P0002'; end if;
  if p_before is not null and p_before < 1 then
    raise exception 'Invalid ledger cursor' using errcode='23514';
  end if;

  select * into latest from ajerni_internal.simulated_deposit_events
    where contract_id=p_contract order by sequence desc limit 1;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id',event.id,'action',event.action,'state',event.state,
    'actor',case when event.actor_id=agreement.lessor_id then 'lessor' else 'tenant' end,
    'amountJod',ajerni_internal.decimal_deposit_jod(event.deposit_fils),
    'returnJod',ajerni_internal.decimal_deposit_jod(event.return_fils),
    'note',event.note,'createdAt',event.created_at
  ) order by event.sequence desc) filter (where event.row_number <= 20),'[]'::jsonb),
    case when count(*) > 20 then min(event.sequence) filter (where event.row_number <= 20) end
    into history,next_before
  from (
    select *,row_number() over (order by sequence desc) from ajerni_internal.simulated_deposit_events
      where contract_id=p_contract and (p_before is null or sequence < p_before)
      order by sequence desc limit 21
  ) event;

  return jsonb_build_object(
    'contractId',agreement.id,'mode','simulated','currency','JOD',
    'state',coalesce(latest.state,'empty'),'latestEventId',latest.id,'events',history,'nextBefore',next_before,
    'amountJod',ajerni_internal.decimal_deposit_jod(latest.deposit_fils),
    'returnJod',ajerni_internal.decimal_deposit_jod(latest.return_fils),
    'actions',ajerni_internal.simulated_deposit_actions(agreement.status,actor=agreement.lessor_id,coalesce(latest.state,'empty'))
  );
end;
$$;

create function public.record_simulated_deposit(
  p_contract uuid,p_key uuid,p_action text,p_expected_event uuid,p_amount_fils bigint,p_note text
)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  agreement public.contracts%rowtype;
  latest ajerni_internal.simulated_deposit_events%rowtype;
  prior ajerni_internal.simulated_deposit_events%rowtype;
  clean_note text := nullif(regexp_replace(p_note,'^[[:space:]]+|[[:space:]]+$','','g'),'');
  lessor_action boolean := p_action in ('propose_hold','propose_settlement');
  current_state text;
  new_state text;
  new_deposit bigint;
  new_return bigint;
begin
  if actor is null then raise exception 'Rental not found' using errcode='P0002'; end if;
  if p_key is null or p_action is null or p_action not in (
    'propose_hold','confirm_hold','dispute_hold','propose_settlement','confirm_settlement','dispute_settlement'
  ) or char_length(clean_note) > 500
     or (lessor_action and (p_amount_fils is null or p_amount_fils not between 0 and 9999999999999))
     or (not lessor_action and p_amount_fils is not null)
     or (p_action='propose_hold' and p_amount_fils=0)
     or (p_action in ('dispute_hold','dispute_settlement') and clean_note is null) then
    raise exception 'Invalid deposit action' using errcode='23514';
  end if;

  -- A key may be reused by the same actor for retry, even when the ledger advances.
  perform pg_advisory_xact_lock(hashtextextended('simulated-deposit:' || actor || ':' || p_key,0));
  select * into agreement from public.contracts where id=p_contract and agreement_type='rent'
    and actor=case when lessor_action then lessor_id else tenant_id end for update;
  if not found then raise exception 'Rental not found' using errcode='P0002'; end if;

  select * into prior from ajerni_internal.simulated_deposit_events where actor_id=actor and request_key=p_key;
  if found then
    if prior.contract_id is distinct from p_contract or prior.action is distinct from p_action
       or prior.expected_event_id is distinct from p_expected_event or prior.note is distinct from clean_note
       or (case when prior.action='propose_hold' then prior.deposit_fils
                when prior.action='propose_settlement' then prior.return_fils end) is distinct from p_amount_fils then
      raise exception 'Deposit request key already used';
    end if;
    return;
  end if;

  select * into latest from ajerni_internal.simulated_deposit_events
    where contract_id=p_contract order by sequence desc limit 1;
  current_state := coalesce(latest.state,'empty');
  if latest.id is distinct from p_expected_event or not (
    p_action=any(ajerni_internal.simulated_deposit_actions(agreement.status,lessor_action,current_state))
  ) then raise exception 'Deposit state changed'; end if;

  new_deposit := case when p_action='propose_hold' then p_amount_fils else latest.deposit_fils end;
  new_return := case when p_action='propose_settlement' then p_amount_fils else latest.return_fils end;
  if p_action='propose_settlement' and (
      new_return > new_deposit or (new_return < new_deposit and clean_note is null)
    ) then raise exception 'Invalid deposit settlement' using errcode='23514'; end if;
  new_state := case p_action
    when 'propose_hold' then 'hold_pending'
    when 'confirm_hold' then 'held'
    when 'dispute_hold' then 'hold_disputed'
    when 'propose_settlement' then 'settlement_pending'
    when 'confirm_settlement' then case when new_return=new_deposit then 'returned' else 'deducted' end
    when 'dispute_settlement' then 'settlement_disputed'
  end;

  insert into ajerni_internal.simulated_deposit_events(
    contract_id,sequence,actor_id,request_key,action,expected_event_id,state,deposit_fils,return_fils,note
  ) values (
    agreement.id,coalesce(latest.sequence,0)+1,actor,p_key,p_action,p_expected_event,new_state,new_deposit,new_return,clean_note
  );
end;
$$;

revoke all on function ajerni_internal.simulated_deposit_actions(public.contract_status,boolean,text),
  ajerni_internal.decimal_deposit_jod(bigint) from public, anon, authenticated;
revoke all on function public.read_simulated_deposit(uuid,integer),
  public.record_simulated_deposit(uuid,uuid,text,uuid,bigint,text) from public, anon, authenticated;
grant execute on function public.read_simulated_deposit(uuid,integer),
  public.record_simulated_deposit(uuid,uuid,text,uuid,bigint,text) to authenticated;

commit;
