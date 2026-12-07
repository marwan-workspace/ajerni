begin;

create table public.maintenance_requests (
  id uuid primary key default gen_random_uuid(),
  contract_id uuid not null references public.contracts(id) on delete restrict,
  reported_by uuid not null references public.profiles(id) on delete restrict,
  title text not null check (char_length(title) between 1 and 120),
  description text not null check (char_length(description) between 1 and 2000),
  priority text not null check (priority in ('routine','urgent')),
  status text not null default 'submitted' check (status in ('submitted','acknowledged','scheduled','completed')),
  scheduled_for timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((status in ('scheduled','completed')) = (scheduled_for is not null))
);
create index maintenance_requests_contract_idx on public.maintenance_requests(contract_id,id);

create table public.maintenance_events (
  id uuid primary key default gen_random_uuid(),
  maintenance_id uuid not null references public.maintenance_requests(id) on delete restrict,
  actor_id uuid not null references public.profiles(id) on delete restrict,
  request_key uuid not null,
  sequence smallint not null check (sequence between 1 and 4),
  status text not null check (status in ('submitted','acknowledged','scheduled','completed')),
  note text check (char_length(note) <= 1000),
  scheduled_for timestamptz,
  created_at timestamptz not null default now(),
  unique (actor_id,request_key),
  unique (maintenance_id,sequence)
);

alter table public.maintenance_requests enable row level security;
alter table public.maintenance_events enable row level security;
revoke all on public.maintenance_requests, public.maintenance_events from public, anon, authenticated;
grant select on public.maintenance_requests to authenticated;
grant select (id,maintenance_id,actor_id,sequence,status,note,scheduled_for,created_at) on public.maintenance_events to authenticated;
create policy maintenance_participants on public.maintenance_requests for select to authenticated
  using (exists(select 1 from public.contracts c where c.id = contract_id));
create policy maintenance_events_participants on public.maintenance_events for select to authenticated
  using (exists(select 1 from public.maintenance_requests r where r.id = maintenance_id));

create function public.submit_maintenance_request(p_contract uuid,p_key uuid,p_title text,p_description text,p_priority text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  agreement_status public.contract_status;
  clean_title text := regexp_replace(p_title, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  clean_description text := regexp_replace(p_description, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  prior public.maintenance_requests%rowtype;
  prior_status text;
  created uuid;
begin
  if p_key is null or clean_title is null or char_length(clean_title) not between 1 and 120
     or clean_description is null or char_length(clean_description) not between 1 and 2000
     or p_priority is null or p_priority not in ('routine','urgent') then
    raise exception 'Invalid maintenance request' using errcode = '23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('maintenance:' || actor || ':' || p_key,0));
  select status into agreement_status from public.contracts where id = p_contract and tenant_id = actor for share;
  if not found then raise exception 'Contract not found' using errcode = 'P0002'; end if;

  select r.* into prior from public.maintenance_events e join public.maintenance_requests r on r.id = e.maintenance_id
    where e.actor_id = actor and e.request_key = p_key;
  if found then
    select status into prior_status from public.maintenance_events where actor_id = actor and request_key = p_key;
    if prior_status <> 'submitted' or prior.contract_id <> p_contract or prior.title <> clean_title
       or prior.description <> clean_description or prior.priority <> p_priority then raise exception 'Maintenance key already used'; end if;
    return prior.id;
  end if;
  if agreement_status <> 'active' then raise exception 'Contract is not active'; end if;

  insert into public.maintenance_requests (contract_id,reported_by,title,description,priority)
    values (p_contract,actor,clean_title,clean_description,p_priority) returning id into created;
  insert into public.maintenance_events (maintenance_id,actor_id,request_key,sequence,status)
    values (created,actor,p_key,1,'submitted');
  return created;
end;
$$;

create function public.advance_maintenance_request(p_id uuid,p_key uuid,p_status text,p_scheduled_for timestamptz,p_note text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  agreement_status public.contract_status;
  target public.maintenance_requests%rowtype;
  prior public.maintenance_events%rowtype;
  clean_note text := nullif(regexp_replace(p_note, '^[[:space:]]+|[[:space:]]+$', '', 'g'),'');
  event_time timestamptz;
  expected_status text;
  next_sequence smallint;
begin
  if p_key is null or p_status is null or p_status not in ('acknowledged','scheduled','completed')
     or (p_status = 'scheduled') <> (p_scheduled_for is not null)
     or (p_scheduled_for is not null and not isfinite(p_scheduled_for)) or char_length(clean_note) > 1000 then
    raise exception 'Invalid maintenance transition' using errcode = '23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('maintenance:' || actor || ':' || p_key,0));
  select c.status into agreement_status from public.contracts c join public.maintenance_requests r on c.id = r.contract_id
    where r.id = p_id and c.lessor_id = actor for share of c;
  if not found then raise exception 'Maintenance request not found' using errcode = 'P0002'; end if;
  select * into strict target from public.maintenance_requests where id = p_id for update;

  select * into prior from public.maintenance_events where actor_id = actor and request_key = p_key;
  if found then
    if prior.maintenance_id <> p_id or prior.status <> p_status or prior.scheduled_for is distinct from p_scheduled_for
       or prior.note is distinct from clean_note then raise exception 'Maintenance key already used'; end if;
    return;
  end if;
  if agreement_status <> 'active' then raise exception 'Contract is not active'; end if;
  event_time := clock_timestamp();
  if p_scheduled_for <= event_time then raise exception 'Schedule must be in the future' using errcode = '23514'; end if;

  select step.previous_status,step.next_sequence into expected_status,next_sequence
  from (values ('acknowledged','submitted',2),('scheduled','acknowledged',3),('completed','scheduled',4))
    as step(next_status,previous_status,next_sequence) where step.next_status = p_status;
  if target.status <> expected_status then raise exception 'Maintenance state changed'; end if;

  update public.maintenance_requests set status=p_status,scheduled_for=coalesce(p_scheduled_for,scheduled_for),updated_at=event_time
    where id=p_id;
  insert into public.maintenance_events(maintenance_id,actor_id,request_key,sequence,status,note,scheduled_for,created_at)
    values(p_id,actor,p_key,next_sequence,p_status,clean_note,p_scheduled_for,event_time);
end;
$$;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'offer_received','offer_countered','offer_accepted','offer_rejected','offer_withdrawn',
  'message_received','viewing_requested','viewing_confirmed','viewing_declined','viewing_cancelled',
  'viewing_reminder','contract_version_reviewed','maintenance_requested','maintenance_acknowledged',
  'maintenance_scheduled','maintenance_completed'
));
create function ajerni_internal.notify_maintenance_event()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.notifications(recipient_id,event_key,kind,resource_id)
  select case when new.actor_id=c.tenant_id then c.lessor_id else c.tenant_id end,
    'maintenance:' || new.id, 'maintenance_' || case new.status when 'submitted' then 'requested' else new.status end,
    new.maintenance_id
  from public.maintenance_requests r join public.contracts c on r.contract_id=c.id
  where r.id=new.maintenance_id and new.actor_id in (c.tenant_id,c.lessor_id)
  on conflict(event_key) do nothing;
  return new;
end;
$$;
create trigger maintenance_event_inbox after insert on public.maintenance_events
  for each row execute function ajerni_internal.notify_maintenance_event();

revoke all on function public.submit_maintenance_request(uuid,uuid,text,text,text),
  public.advance_maintenance_request(uuid,uuid,text,timestamptz,text),
  ajerni_internal.notify_maintenance_event() from public, anon, authenticated;
grant execute on function public.submit_maintenance_request(uuid,uuid,text,text,text),
  public.advance_maintenance_request(uuid,uuid,text,timestamptz,text) to authenticated;

commit;
