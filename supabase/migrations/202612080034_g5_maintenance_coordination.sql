begin;

create table ajerni_internal.maintenance_assignments (
  id uuid primary key default gen_random_uuid(),
  maintenance_id uuid not null references public.maintenance_requests(id) on delete cascade,
  actor_id uuid not null references public.profiles(id) on delete restrict,
  request_key uuid not null,
  expected_id uuid,
  sequence integer not null check (sequence > 0),
  coordinator text check (coordinator in ('lessor','tenant')),
  created_at timestamptz not null default statement_timestamp(),
  unique (actor_id,request_key),
  unique (maintenance_id,sequence)
);

alter table ajerni_internal.maintenance_assignments enable row level security;
revoke all on ajerni_internal.maintenance_assignments from public,anon,authenticated;

create function public.list_maintenance_assignments(p_id uuid,p_before integer)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  allowed boolean;
  latest ajerni_internal.maintenance_assignments%rowtype;
  history jsonb;
  next_before integer;
begin
  select c.status='active' and r.status<>'completed' and c.lessor_id=auth.uid() into allowed
    from public.maintenance_requests r join public.contracts c on c.id=r.contract_id
    where r.id=p_id and auth.uid() in (c.lessor_id,c.tenant_id);
  if not found then raise exception 'Maintenance request not found' using errcode='P0002'; end if;
  if p_before is not null and p_before<1 then raise exception 'Invalid history cursor' using errcode='23514'; end if;

  select * into latest from ajerni_internal.maintenance_assignments
    where maintenance_id=p_id order by sequence desc limit 1;
  select coalesce(jsonb_agg(jsonb_build_object('id',entry.id,'coordinator',entry.coordinator,'createdAt',entry.created_at)
    order by entry.sequence desc) filter (where entry.row_number<=20),'[]'::jsonb),
    case when count(*)>20 then min(entry.sequence) filter (where entry.row_number<=20) end
    into history,next_before
  from (
    select *,row_number() over (order by sequence desc) from ajerni_internal.maintenance_assignments
    where maintenance_id=p_id and (p_before is null or sequence<p_before)
    order by sequence desc limit 21
  ) entry;

  return jsonb_build_object('maintenanceId',p_id,'mayAssign',allowed,'latestEventId',latest.id,
    'coordinator',latest.coordinator,'events',history,'nextBefore',next_before);
end;
$$;

create function public.assign_maintenance_coordinator(p_id uuid,p_key uuid,p_expected uuid,p_coordinator text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  agreement_status public.contract_status;
  request_status text;
  latest ajerni_internal.maintenance_assignments%rowtype;
  prior ajerni_internal.maintenance_assignments%rowtype;
begin
  if actor is null then raise exception 'Maintenance request not found' using errcode='P0002'; end if;
  if p_key is null or (p_coordinator is not null and p_coordinator not in ('tenant','lessor')) then
    raise exception 'Invalid maintenance coordinator' using errcode='23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('maintenance-assignment:' || actor || ':' || p_key,0));
  select c.status into agreement_status from public.maintenance_requests r join public.contracts c on c.id=r.contract_id
    where r.id=p_id and actor=c.lessor_id for share of c;
  if not found then raise exception 'Maintenance request not found' using errcode='P0002'; end if;
  select r.status into request_status from public.maintenance_requests r where r.id=p_id for update;
  if not found then raise exception 'Maintenance request not found' using errcode='P0002'; end if;

  select * into prior from ajerni_internal.maintenance_assignments where actor_id=actor and request_key=p_key;
  if found then
    if prior.maintenance_id<>p_id or prior.expected_id is distinct from p_expected or prior.coordinator is distinct from p_coordinator then
      raise exception 'Assignment key already used';
    end if;
    return;
  end if;
  select * into latest from ajerni_internal.maintenance_assignments
    where maintenance_id=p_id order by sequence desc limit 1;
  if agreement_status<>'active' or request_status='completed' or latest.id is distinct from p_expected
     or latest.coordinator is not distinct from p_coordinator then
    raise exception 'Maintenance assignment cannot be changed';
  end if;

  insert into ajerni_internal.maintenance_assignments(maintenance_id,actor_id,request_key,expected_id,sequence,coordinator)
    values(p_id,actor,p_key,p_expected,coalesce(latest.sequence,0)+1,p_coordinator);
end;
$$;

revoke all on function public.list_maintenance_assignments(uuid,integer),
  public.assign_maintenance_coordinator(uuid,uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.list_maintenance_assignments(uuid,integer),
  public.assign_maintenance_coordinator(uuid,uuid,uuid,text) to authenticated;

commit;
