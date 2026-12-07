begin;

create table public.listing_reports (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties(id) on delete restrict,
  reporter_id uuid not null references public.profiles(id) on delete restrict,
  request_id uuid not null,
  reason text not null check (reason in ('suspected_fraud','misleading_information','inappropriate_content','other')),
  details text check (char_length(details) <= 1000),
  status text not null default 'submitted' check (status in ('submitted','dismissed','escalated')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (reporter_id, request_id)
);
create index listing_reports_reporter_idx on public.listing_reports(reporter_id,id);
create index listing_reports_status_idx on public.listing_reports(status,id);
alter table public.listing_reports enable row level security;
revoke all on public.listing_reports from public, anon, authenticated;
grant select (id,property_id,reason,status,created_at,updated_at) on public.listing_reports to authenticated;
create policy listing_reports_own on public.listing_reports for select to authenticated
  using (reporter_id = (select auth.uid()));

create table ajerni_internal.listing_report_reviewers (
  profile_id uuid primary key references public.profiles(id) on delete restrict,
  granted_at timestamptz not null default now(),
  revoked_at timestamptz
);
create table ajerni_internal.listing_report_decisions (
  report_id uuid primary key references public.listing_reports(id) on delete restrict,
  reviewer_id uuid not null references ajerni_internal.listing_report_reviewers(profile_id) on delete restrict,
  decision text not null check (decision in ('dismissed','escalated')),
  rationale text not null check (char_length(rationale) between 1 and 500),
  decided_at timestamptz not null
);
revoke all on ajerni_internal.listing_report_reviewers, ajerni_internal.listing_report_decisions
  from public, anon, authenticated;

create function public.submit_listing_report(p_property_id uuid, p_request_id uuid, p_reason text, p_details text default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  clean_details text := nullif(regexp_replace(p_details, '^[[:space:]]+|[[:space:]]+$', '', 'g'), '');
  previous public.listing_reports%rowtype;
  owner uuid;
begin
  if not exists (select 1 from public.profiles where id = actor) then
    raise exception 'Initialize a profile before reporting' using errcode = '42501';
  end if;
  if p_property_id is null or p_request_id is null or p_reason is null
     or p_reason not in ('suspected_fraud','misleading_information','inappropriate_content','other')
     or char_length(clean_details) > 1000 then
    raise exception 'Invalid listing report' using errcode = '23514';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('listing-report:' || actor || ':' || p_request_id, 0));
  select * into previous from public.listing_reports where reporter_id = actor and request_id = p_request_id;
  if found then
    if previous.property_id <> p_property_id or previous.reason <> p_reason
       or previous.details is distinct from clean_details then raise exception 'Report key already used'; end if;
    return previous.id;
  end if;
  select owner_id into owner from public.properties where id = p_property_id and status = 'available' for share;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  if owner = actor then raise exception 'Cannot report an owned listing' using errcode = '42501'; end if;

  insert into public.listing_reports (property_id,reporter_id,request_id,reason,details)
    values (p_property_id,actor,p_request_id,p_reason,clean_details) returning id into previous.id;
  return previous.id;
end;
$$;

create function public.list_listing_report_queue(p_status text, p_cursor uuid, p_limit integer)
returns table (id uuid, property_id uuid, reason text, status text, created_at timestamptz,
  updated_at timestamptz, details text, reviewed_by uuid, rationale text, reviewed_at timestamptz)
language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if not exists (select 1 from ajerni_internal.listing_report_reviewers where profile_id = actor and revoked_at is null) then
    raise exception 'Report review access required' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('submitted','dismissed','escalated') or p_limit is null or p_limit not between 1 and 51 then
    raise exception 'Invalid queue query' using errcode = '23514';
  end if;
  return query
    select r.id,r.property_id,r.reason,r.status,r.created_at,r.updated_at,r.details,d.reviewer_id,d.rationale,d.decided_at
    from public.listing_reports as r
    left join ajerni_internal.listing_report_decisions as d on d.report_id = r.id
    where r.reporter_id <> actor and r.status = p_status and (p_cursor is null or r.id > p_cursor)
    order by r.id limit p_limit;
end;
$$;

create function public.decide_listing_report(p_report_id uuid, p_decision text, p_rationale text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  clean_rationale text := regexp_replace(p_rationale, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  target public.listing_reports%rowtype;
  previous ajerni_internal.listing_report_decisions%rowtype;
  decided timestamptz := statement_timestamp();
begin
  perform 1 from ajerni_internal.listing_report_reviewers where profile_id = actor and revoked_at is null for share;
  if not found then raise exception 'Report review access required' using errcode = '42501'; end if;
  if p_decision is null or p_decision not in ('dismissed','escalated') or clean_rationale is null
     or char_length(clean_rationale) not between 1 and 500 then
    raise exception 'Invalid report decision' using errcode = '23514';
  end if;

  select * into target from public.listing_reports where id = p_report_id and reporter_id <> actor for update;
  if not found then raise exception 'Report not found' using errcode = 'P0002'; end if;
  if target.status <> 'submitted' then
    select * into previous from ajerni_internal.listing_report_decisions where report_id = target.id;
    if previous.reviewer_id = actor and previous.decision = p_decision and previous.rationale = clean_rationale then return; end if;
    raise exception 'Report was already reviewed';
  end if;

  insert into ajerni_internal.listing_report_decisions (report_id,reviewer_id,decision,rationale,decided_at)
    values (target.id,actor,p_decision,clean_rationale,decided);
  update public.listing_reports set status=p_decision,updated_at=decided where id=target.id;
end;
$$;

revoke all on function public.submit_listing_report(uuid,uuid,text,text),
  public.list_listing_report_queue(text,uuid,integer), public.decide_listing_report(uuid,text,text)
  from public, anon, authenticated;
grant execute on function public.submit_listing_report(uuid,uuid,text,text),
  public.list_listing_report_queue(text,uuid,integer), public.decide_listing_report(uuid,text,text)
  to authenticated;

commit;
