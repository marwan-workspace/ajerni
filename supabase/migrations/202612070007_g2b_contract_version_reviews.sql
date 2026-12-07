begin;

create table public.contract_version_reviews (
  id uuid primary key default gen_random_uuid(),
  version_id uuid not null references public.contract_versions(id) on delete restrict,
  reviewer_id uuid not null references public.profiles(id) on delete restrict,
  decision text not null check (decision in ('approved', 'changes_requested')),
  note text check (note is null or length(note) <= 1000),
  created_at timestamptz not null default now(),
  unique (version_id, reviewer_id)
);

alter table public.contract_version_reviews enable row level security;
revoke all on public.contract_version_reviews from public, anon, authenticated;
grant select on public.contract_version_reviews to authenticated;

create policy contract_version_reviews_participants on public.contract_version_reviews
for select to authenticated using (exists (
  select 1 from public.contract_versions where id = version_id
));

create function public.record_contract_version_review(
  p_contract_id uuid, p_version_id uuid, p_decision text, p_note text default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  contract_row public.contracts%rowtype;
  version_row public.contract_versions%rowtype;
  review_row public.contract_version_reviews%rowtype;
begin
  -- Future version writers must use the same contract lock before adding
  -- a new version. Reviews of an old version remain visible as history.
  select * into contract_row from public.contracts
  where id = p_contract_id and actor in (lessor_id, tenant_id) for update;
  if not found then raise exception 'Contract not found' using errcode = 'P0002'; end if;

  select * into version_row from public.contract_versions
    where id = p_version_id and contract_id = contract_row.id;
  if not found then raise exception 'Contract version not found' using errcode = 'P0002'; end if;
  if p_decision is null or p_decision not in ('approved', 'changes_requested') or length(p_note) > 1000 then
    raise exception 'Invalid version review' using errcode = '23514';
  end if;

  select * into review_row from public.contract_version_reviews
    where version_id = version_row.id and reviewer_id = actor;
  if found then
    if review_row.decision is distinct from p_decision or review_row.note is distinct from p_note then
      raise exception 'This participant already reviewed the version';
    end if;
    return review_row.id;
  end if;

  if contract_row.status <> 'draft' or exists (
    select 1 from public.contract_versions where contract_id = contract_row.id and version_no > version_row.version_no
  ) then
    raise exception 'This version is not open for review';
  end if;

  insert into public.contract_version_reviews(version_id, reviewer_id, decision, note)
  values (version_row.id, actor, p_decision, p_note)
  returning * into review_row;
  return review_row.id;
end;
$$;

revoke all on function public.record_contract_version_review(uuid,uuid,text,text)
  from public, anon, authenticated;
grant execute on function public.record_contract_version_review(uuid,uuid,text,text)
  to authenticated;

commit;
