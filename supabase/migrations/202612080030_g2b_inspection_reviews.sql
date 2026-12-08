begin;

create table ajerni_internal.inspection_reviews (
  inspection_id uuid primary key references public.inspections(id) on delete restrict,
  reviewer_id uuid not null references public.profiles(id) on delete restrict,
  decision text not null check (decision in ('acknowledged','disagreed')),
  note text check (note is null or char_length(note) between 1 and 1000),
  recorded_at timestamptz not null default statement_timestamp(),
  check (decision <> 'disagreed' or note is not null)
);
alter table ajerni_internal.inspection_reviews enable row level security;
revoke all on ajerni_internal.inspection_reviews from public, anon, authenticated;

create function public.read_inspection_review(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  result jsonb;
begin
  select jsonb_build_object(
    'mayRespond', report.inspector_id <> actor and agreement.status in ('active','completed') and review.inspection_id is null,
    'response', case when review.inspection_id is not null then jsonb_build_object(
      'decision', review.decision,
      'note', review.note,
      'recordedAt', review.recorded_at
    ) end
  ) into result
  from public.inspections report
  join public.contracts agreement on agreement.id = report.contract_id
  left join ajerni_internal.inspection_reviews review on review.inspection_id = report.id
  where report.id = p_id and report.request_id is not null
    and actor in (agreement.lessor_id, agreement.tenant_id)
    and report.inspector_id in (agreement.lessor_id, agreement.tenant_id);
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;
  return result;
end;
$$;

create function public.respond_to_inspection(p_id uuid,p_decision text,p_note text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  clean_note text := nullif(regexp_replace(p_note,'^[[:space:]]+|[[:space:]]+$','','g'),'');
  agreement_status public.contract_status;
  review ajerni_internal.inspection_reviews%rowtype;
begin
  -- Lock the agreement first, consistent with photo reservations.
  select agreement.status into agreement_status
  from public.inspections report join public.contracts agreement on agreement.id = report.contract_id
  where report.id = p_id and report.request_id is not null
    and actor in (agreement.lessor_id, agreement.tenant_id)
    and report.inspector_id in (agreement.lessor_id, agreement.tenant_id)
    and report.inspector_id <> actor
  for share of agreement;
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;
  if p_decision is null or p_decision not in ('acknowledged','disagreed')
    or char_length(clean_note) > 1000 or (p_decision = 'disagreed' and clean_note is null) then
    raise exception 'Invalid inspection response' using errcode = '23514';
  end if;

  perform 1 from public.inspections where id = p_id for update;
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;
  select * into review from ajerni_internal.inspection_reviews where inspection_id = p_id;
  if found then
    if review.reviewer_id = actor and review.decision = p_decision and review.note is not distinct from clean_note then
      return;
    end if;
    raise exception 'Inspection response is already recorded';
  end if;
  if agreement_status not in ('active','completed') then
    raise exception 'Inspection is closed to responses';
  end if;
  insert into ajerni_internal.inspection_reviews(inspection_id,reviewer_id,decision,note)
    values (p_id,actor,p_decision,clean_note);
end;
$$;

revoke all on function public.read_inspection_review(uuid), public.respond_to_inspection(uuid,text,text)
  from public, anon, authenticated;
grant execute on function public.read_inspection_review(uuid), public.respond_to_inspection(uuid,text,text)
  to authenticated;

commit;
