begin;

create table ajerni_internal.conversation_report_reviewers (
  profile_id uuid primary key references public.profiles(id) on delete restrict,
  granted_at timestamptz not null default now(),
  revoked_at timestamptz
);
create table ajerni_internal.conversation_reports (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.listing_conversations(id) on delete restrict,
  reporter_id uuid not null references public.profiles(id) on delete restrict,
  subject_id uuid not null references public.profiles(id) on delete restrict,
  request_id uuid not null,
  kind text not null check (kind in ('account','message')),
  message_id uuid references public.listing_messages(id) on delete restrict,
  evidence text check (char_length(evidence) <= 4000),
  reason text not null check (reason in ('suspected_fraud','inappropriate_content','other')),
  details text check (char_length(details) <= 1000),
  status text not null default 'submitted' check (status in ('submitted','dismissed','escalated')),
  created_at timestamptz not null default now(),
  reviewer_id uuid references ajerni_internal.conversation_report_reviewers(profile_id) on delete restrict,
  rationale text check (char_length(rationale) between 1 and 500),
  reviewed_at timestamptz,
  unique (reporter_id,request_id),
  check (reporter_id <> subject_id),
  check ((kind = 'message') = (message_id is not null)),
  check ((kind = 'message') = (evidence is not null)),
  check ((status = 'submitted' and reviewer_id is null and rationale is null and reviewed_at is null)
    or (status <> 'submitted' and reviewer_id is not null and rationale is not null and reviewed_at is not null))
);
create index conversation_reports_by_author on ajerni_internal.conversation_reports(reporter_id,id);
create index conversation_reports_by_status on ajerni_internal.conversation_reports(status,id);
alter table ajerni_internal.conversation_reports enable row level security;
alter table ajerni_internal.conversation_report_reviewers enable row level security;
revoke all on ajerni_internal.conversation_reports, ajerni_internal.conversation_report_reviewers
  from public, anon, authenticated;

create function public.has_conversation_report_review_access()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from ajerni_internal.conversation_report_reviewers
    where profile_id = (select auth.uid()) and revoked_at is null)
$$;

create function public.submit_conversation_report(
  p_thread uuid,p_kind text,p_message uuid,p_request uuid,p_reason text,p_details text
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  counterpart uuid;
  submitted_message public.listing_messages%rowtype;
  clean_details text := nullif(regexp_replace(p_details,'^[[:space:]]+|[[:space:]]+$','','g'),'');
  saved ajerni_internal.conversation_reports%rowtype;
begin
  select case when inquirer_id = actor then owner_id else inquirer_id end into counterpart
    from public.listing_conversations where id = p_thread and actor in (inquirer_id,owner_id);
  if not found then raise exception 'Conversation not found' using errcode = 'P0002'; end if;
  if p_request is null or p_kind is null or p_kind not in ('account','message')
    or (p_kind = 'message') <> (p_message is not null) or p_reason is null
    or p_reason not in ('suspected_fraud','inappropriate_content','other') or char_length(clean_details) > 1000 then
    raise exception 'Invalid conversation report' using errcode = '23514';
  end if;
  if p_kind = 'message' then
    select * into submitted_message from public.listing_messages
      where id = p_message and conversation_id = p_thread and sender_id = counterpart;
    if not found then raise exception 'Message not found' using errcode = 'P0002'; end if;
  end if;
  insert into ajerni_internal.conversation_reports (
    conversation_id,reporter_id,subject_id,request_id,kind,message_id,evidence,reason,details
  ) values (
    p_thread,actor,counterpart,p_request,p_kind,p_message,submitted_message.body,p_reason,clean_details
  ) on conflict (reporter_id,request_id) do nothing returning * into saved;
  if not found then
    select * into strict saved from ajerni_internal.conversation_reports
      where reporter_id = actor and request_id = p_request;
    if saved.conversation_id <> p_thread or saved.kind <> p_kind or saved.message_id is distinct from p_message
      or saved.reason <> p_reason or saved.details is distinct from clean_details then
      raise exception 'Report request was already used with different details';
    end if;
  end if;
  return saved.id;
end;
$$;

create function public.list_conversation_reports(p_staff boolean,p_status text,p_cursor uuid,p_limit integer)
returns table (id uuid,kind text,reason text,status text,created_at timestamptz,details text,evidence text,rationale text,subject_id uuid)
language plpgsql stable security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if p_staff is null or p_limit is null or p_limit not between 1 and 51
    or (p_status is not null and p_status not in ('submitted','dismissed','escalated')) then
    raise exception 'Invalid conversation reports query' using errcode = '23514';
  end if;
  if p_staff and not public.has_conversation_report_review_access() then
    raise exception 'Conversation report reviewer access required' using errcode = '42501';
  end if;
  return query select report.id,report.kind,report.reason,report.status,report.created_at,
    case when p_staff then report.details end,
    case when p_staff then report.evidence end,
    case when p_staff then report.rationale end,
    case when p_staff then report.subject_id end
  from ajerni_internal.conversation_reports report
  where (case when p_staff then actor not in (report.reporter_id,report.subject_id) else report.reporter_id = actor end)
    and (p_status is null or report.status = p_status) and (p_cursor is null or report.id > p_cursor)
  order by report.id limit p_limit;
end;
$$;

create function public.decide_conversation_report(p_id uuid,p_decision text,p_rationale text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  clean_rationale text := regexp_replace(p_rationale,'^[[:space:]]+|[[:space:]]+$','','g');
  report ajerni_internal.conversation_reports%rowtype;
begin
  perform 1 from ajerni_internal.conversation_report_reviewers where profile_id = actor and revoked_at is null for share;
  if not found then raise exception 'Conversation report reviewer access required' using errcode = '42501'; end if;
  if p_decision is null or p_decision not in ('dismissed','escalated')
    or clean_rationale is null or char_length(clean_rationale) not between 1 and 500 then
    raise exception 'Invalid decision' using errcode = '23514';
  end if;
  select * into report from ajerni_internal.conversation_reports
    where id = p_id and actor not in (reporter_id,subject_id) for update;
  if not found then raise exception 'Conversation report not found' using errcode = 'P0002'; end if;
  if report.status <> 'submitted' then
    if report.reviewer_id = actor and report.status = p_decision and report.rationale = clean_rationale then return; end if;
    raise exception 'The report was already decided';
  end if;
  update ajerni_internal.conversation_reports set status = p_decision, rationale = clean_rationale,
    reviewer_id = actor, reviewed_at = statement_timestamp() where id = p_id;
end;
$$;

revoke all on function public.has_conversation_report_review_access(),
  public.submit_conversation_report(uuid,text,uuid,uuid,text,text),
  public.list_conversation_reports(boolean,text,uuid,integer), public.decide_conversation_report(uuid,text,text)
  from public, anon, authenticated;
grant execute on function public.has_conversation_report_review_access(),
  public.submit_conversation_report(uuid,text,uuid,uuid,text,text),
  public.list_conversation_reports(boolean,text,uuid,integer), public.decide_conversation_report(uuid,text,text)
  to authenticated;

commit;
