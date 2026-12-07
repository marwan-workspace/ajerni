begin;

create table public.listing_report_appeals (
  report_id uuid primary key references public.listing_reports(id) on delete restrict,
  grounds text not null check (char_length(grounds) between 1 and 1000),
  status text not null default 'submitted' check (status in ('submitted','dismissal_confirmed','escalated')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index listing_report_appeals_status_idx on public.listing_report_appeals(status,report_id);
alter table public.listing_report_appeals enable row level security;
revoke all on public.listing_report_appeals from public, anon, authenticated;
grant select (report_id,status,created_at,updated_at) on public.listing_report_appeals to authenticated;
create policy listing_report_appeals_own on public.listing_report_appeals for select to authenticated
  using (exists (select 1 from public.listing_reports r where r.id = listing_report_appeals.report_id));

create table ajerni_internal.listing_report_appeal_decisions (
  report_id uuid primary key references public.listing_report_appeals(report_id) on delete restrict,
  reviewer_id uuid not null references ajerni_internal.listing_report_reviewers(profile_id) on delete restrict,
  decision text not null check (decision in ('dismissal_confirmed','escalated')),
  rationale text not null check (char_length(rationale) between 1 and 500),
  decided_at timestamptz not null
);
revoke all on ajerni_internal.listing_report_appeal_decisions from public, anon, authenticated;

create function public.submit_listing_report_appeal(p_report_id uuid, p_grounds text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  clean_grounds text := regexp_replace(p_grounds, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  target_status text;
  previous_grounds text;
begin
  select status into target_status from public.listing_reports
    where id = p_report_id and reporter_id = actor for update;
  if not found then raise exception 'Report not found' using errcode = 'P0002'; end if;
  if clean_grounds is null or char_length(clean_grounds) not between 1 and 1000 then
    raise exception 'Invalid appeal grounds' using errcode = '23514';
  end if;

  select grounds into previous_grounds from public.listing_report_appeals where report_id = p_report_id;
  if found then
    if previous_grounds = clean_grounds then return; end if;
    raise exception 'An appeal already exists';
  end if;
  if target_status <> 'dismissed' or not exists (
      select 1 from ajerni_internal.listing_report_decisions where report_id = p_report_id and decision = 'dismissed'
  ) then raise exception 'Report is not eligible for appeal'; end if;

  insert into public.listing_report_appeals (report_id,grounds) values (p_report_id,clean_grounds);
end;
$$;

create function public.list_listing_report_appeal_queue(p_status text, p_cursor uuid, p_limit integer)
returns table (report_id uuid, property_id uuid, status text, created_at timestamptz, updated_at timestamptz,
  report_reason text, report_details text, grounds text, dismissal_rationale text,
  reviewed_by uuid, rationale text, reviewed_at timestamptz)
language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if not exists (select 1 from ajerni_internal.listing_report_reviewers where profile_id = actor and revoked_at is null) then
    raise exception 'Report review access required' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('submitted','dismissal_confirmed','escalated')
     or p_limit is null or p_limit not between 1 and 51 then
    raise exception 'Invalid appeal queue query' using errcode = '23514';
  end if;

  return query
    select a.report_id,r.property_id,a.status,a.created_at,a.updated_at,r.reason,r.details,a.grounds,d.rationale,
      outcome.reviewer_id,outcome.rationale,outcome.decided_at
    from public.listing_report_appeals a
    join public.listing_reports r on r.id = a.report_id
    join public.properties p on p.id = r.property_id
    join ajerni_internal.listing_report_decisions d on d.report_id = r.id
    left join ajerni_internal.listing_report_appeal_decisions outcome on outcome.report_id = a.report_id
    where actor not in (r.reporter_id,p.owner_id,d.reviewer_id) and a.status = p_status
      and (p_cursor is null or a.report_id > p_cursor)
    order by a.report_id limit p_limit;
end;
$$;

create function public.decide_listing_report_appeal(p_report_id uuid, p_decision text, p_rationale text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  clean_rationale text := regexp_replace(p_rationale, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  target public.listing_report_appeals%rowtype;
  previous ajerni_internal.listing_report_appeal_decisions%rowtype;
  decided timestamptz;
begin
  perform 1 from ajerni_internal.listing_report_reviewers where profile_id = actor and revoked_at is null for share;
  if not found then raise exception 'Report review access required' using errcode = '42501'; end if;
  if p_decision is null or p_decision not in ('dismissal_confirmed','escalated') or clean_rationale is null
     or char_length(clean_rationale) not between 1 and 500 then
    raise exception 'Invalid appeal decision' using errcode = '23514';
  end if;

  perform 1 from public.listing_reports r
    join public.properties p on p.id = r.property_id
    join ajerni_internal.listing_report_decisions d on d.report_id = r.id and d.decision = 'dismissed'
    where r.id = p_report_id and actor not in (r.reporter_id,p.owner_id,d.reviewer_id) for update of r;
  if not found then raise exception 'Appeal not found' using errcode = 'P0002'; end if;
  select * into target from public.listing_report_appeals where report_id = p_report_id for update;
  if not found then raise exception 'Appeal not found' using errcode = 'P0002'; end if;

  if target.status <> 'submitted' then
    select * into previous from ajerni_internal.listing_report_appeal_decisions where report_id = p_report_id;
    if previous.reviewer_id = actor and previous.decision = p_decision and previous.rationale = clean_rationale then return; end if;
    raise exception 'Appeal was already reviewed';
  end if;

  decided := clock_timestamp();
  insert into ajerni_internal.listing_report_appeal_decisions (report_id,reviewer_id,decision,rationale,decided_at)
    values (p_report_id,actor,p_decision,clean_rationale,decided);
  update public.listing_report_appeals set status = p_decision,updated_at = decided where report_id = p_report_id;
  if p_decision = 'escalated' then
    update public.listing_reports set status = 'escalated',updated_at = decided where id = p_report_id;
  end if;
end;
$$;

-- An escalated report shows the appeal outcome. The original dismissal stays in the audit trail.
create or replace function public.list_listing_report_queue(p_status text, p_cursor uuid, p_limit integer)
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
    select r.id,r.property_id,r.reason,r.status,r.created_at,r.updated_at,r.details,
      coalesce(a.reviewer_id,d.reviewer_id),coalesce(a.rationale,d.rationale),coalesce(a.decided_at,d.decided_at)
    from public.listing_reports r
    join public.properties p on p.id = r.property_id
    left join ajerni_internal.listing_report_decisions d on d.report_id = r.id
    left join ajerni_internal.listing_report_appeal_decisions a on a.report_id = r.id and a.decision = 'escalated'
    where actor not in (r.reporter_id,p.owner_id) and r.status = p_status and (p_cursor is null or r.id > p_cursor)
    order by r.id limit p_limit;
end;
$$;

create or replace function public.decide_listing_report(p_report_id uuid, p_decision text, p_rationale text)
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

  select r.* into target from public.listing_reports r join public.properties p on p.id = r.property_id
    where r.id = p_report_id and actor not in (r.reporter_id,p.owner_id) for update of r;
  if not found then raise exception 'Report not found' using errcode = 'P0002'; end if;
  if target.status <> 'submitted' then
    select * into previous from ajerni_internal.listing_report_decisions where report_id = target.id;
    if previous.reviewer_id = actor and previous.decision = p_decision and previous.rationale = clean_rationale then return; end if;
    raise exception 'Report was already reviewed';
  end if;

  insert into ajerni_internal.listing_report_decisions (report_id,reviewer_id,decision,rationale,decided_at)
    values (target.id,actor,p_decision,clean_rationale,decided);
  update public.listing_reports set status = p_decision,updated_at = decided where id = target.id;
end;
$$;

revoke all on function public.submit_listing_report_appeal(uuid,text),
  public.list_listing_report_appeal_queue(text,uuid,integer), public.decide_listing_report_appeal(uuid,text,text)
  from public, anon, authenticated;
grant execute on function public.submit_listing_report_appeal(uuid,text),
  public.list_listing_report_appeal_queue(text,uuid,integer), public.decide_listing_report_appeal(uuid,text,text)
  to authenticated;

commit;
