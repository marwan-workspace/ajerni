begin;

alter table public.inspections add column request_id uuid;
alter table public.inspections add constraint inspections_author_request_key unique (inspector_id, request_id);
create index inspections_contract_page_idx on public.inspections(contract_id, id) where request_id is not null;

create table public.inspection_findings (
  inspection_id uuid not null references public.inspections(id) on delete restrict,
  position smallint not null check (position between 1 and 50),
  room text not null check (length(room) <= 80 and room ~ '[^[:space:]]'),
  item text not null check (length(item) <= 120 and item ~ '[^[:space:]]'),
  condition text not null check (condition in ('good', 'wear', 'damage', 'not_checked')),
  note text check (note is null or length(note) <= 1000),
  primary key (inspection_id, position)
);

alter table public.inspection_findings enable row level security;
revoke all on public.inspections, public.inspection_findings from public, anon, authenticated;
grant select (id, contract_id, inspector_id, type, inspection_date, summary_notes)
  on public.inspections to authenticated;
grant select on public.inspection_findings to authenticated;

-- Keep historical unstructured rows out until ownership and content are reconciled.
-- The API has no read access to legacy photos or defect JSON.
create policy inspections_contract_participants on public.inspections
for select to authenticated using (
  request_id is not null and exists (select 1 from public.contracts where id = contract_id)
);

create policy inspection_findings_contract_participants on public.inspection_findings
for select to authenticated using (exists (
  select 1 from public.inspections where id = inspection_id
));

create function public.submit_handover_inspection(
  p_contract_id uuid, p_request_id uuid, p_type text, p_findings jsonb, p_summary_notes text default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  agreement public.contracts%rowtype;
  report public.inspections%rowtype;
  entry jsonb;
  normalized jsonb;
  previous_findings jsonb;
begin
  select * into agreement from public.contracts
    where id = p_contract_id and actor in (lessor_id, tenant_id) for share;
  if not found then raise exception 'Contract not found' using errcode = 'P0002'; end if;

  if p_request_id is null or p_type is null
     or p_type not in ('check_in', 'check_out', 'routine')
     or length(p_summary_notes) > 2000 or jsonb_typeof(p_findings) is distinct from 'array' then
    raise exception 'Invalid inspection' using errcode = '23514';
  end if;
  if jsonb_array_length(p_findings) not between 1 and 50 then
    raise exception 'Inspection requires between one and fifty findings' using errcode = '23514';
  end if;

  for entry in select value from jsonb_array_elements(p_findings) loop
    if jsonb_typeof(entry) is distinct from 'object' then
      raise exception 'Invalid finding' using errcode = '23514';
    end if;
    if (entry - array['room','item','condition','note']) <> '{}'::jsonb
       or jsonb_typeof(entry->'room') is distinct from 'string'
       or jsonb_typeof(entry->'item') is distinct from 'string'
       or jsonb_typeof(entry->'condition') is distinct from 'string'
       or entry->>'condition' not in ('good','wear','damage','not_checked')
       or entry->>'room' !~ '[^[:space:]]' or length(entry->>'room') > 80
       or entry->>'item' !~ '[^[:space:]]' or length(entry->>'item') > 120
       or (entry ? 'note' and jsonb_typeof(entry->'note') not in ('null','string'))
       or length(entry->>'note') > 1000 then
      raise exception 'Invalid finding' using errcode = '23514';
    end if;
  end loop;

  select jsonb_agg(jsonb_build_object('room', f.value->>'room', 'item', f.value->>'item',
     'condition', f.value->>'condition', 'note', f.value->>'note') order by f.ordinality)
    into normalized
  from jsonb_array_elements(p_findings) with ordinality as f(value, ordinality);

  perform pg_advisory_xact_lock(hashtextextended('inspection:' || actor::text || ':' || p_request_id::text, 0));
  select * into report from public.inspections where inspector_id = actor and request_id = p_request_id;
  if found then
    select jsonb_agg(jsonb_build_object('room', room, 'item', item,
      'condition', condition, 'note', note) order by position)
      into previous_findings from public.inspection_findings where inspection_id = report.id;
    if report.contract_id <> agreement.id or report.type::text <> p_type
      or report.summary_notes is distinct from p_summary_notes
      or previous_findings is distinct from normalized then
      raise exception 'Request key already used';
    end if;
    return report.id;
  end if;

  if agreement.status <> 'active' then
    raise exception 'Only active contracts accept new inspection reports';
  end if;

  insert into public.inspections (contract_id, inspector_id, request_id, type, summary_notes, inspection_date, created_at)
  values (agreement.id, actor, p_request_id, p_type::public.inspection_type, p_summary_notes, now(), now())
  returning * into report;

  insert into public.inspection_findings(inspection_id, position, room, item, condition, note)
  select report.id, f.ordinality::smallint,
    f.value->>'room', f.value->>'item', f.value->>'condition', f.value->>'note'
  from jsonb_array_elements(normalized) with ordinality as f(value, ordinality);
  return report.id;
end;
$$;

revoke all on function public.submit_handover_inspection(uuid, uuid, text, jsonb, text)
  from public, anon, authenticated;
grant execute on function public.submit_handover_inspection(uuid, uuid, text, jsonb, text)
  to authenticated;

commit;
