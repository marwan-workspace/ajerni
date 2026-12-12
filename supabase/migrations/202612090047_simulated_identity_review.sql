begin;

create table ajerni_internal.demo_identity_reviewers (
  profile_id uuid primary key references public.profiles(id) on delete cascade
);

create table ajerni_internal.demo_identity_cases (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid not null unique references public.profiles(id) on delete cascade,
  scenario text not null check (scenario in ('sample_match','sample_incomplete')),
  created_at timestamptz not null default clock_timestamp(),
  decision text check (decision in ('demo_approved','demo_declined')),
  reviewer_id uuid references public.profiles(id) on delete restrict,
  reviewed_at timestamptz,
  check (reviewer_id <> actor_id),
  check ((decision is null and reviewer_id is null and reviewed_at is null)
    or (decision is not null and reviewer_id is not null and reviewed_at is not null))
);

alter table ajerni_internal.demo_identity_cases enable row level security;
alter table ajerni_internal.demo_identity_reviewers enable row level security;
revoke all on ajerni_internal.demo_identity_cases, ajerni_internal.demo_identity_reviewers
  from public, anon, authenticated, service_role;

create function ajerni_internal.require_demo_identity_actor(p_actor uuid)
returns void language plpgsql stable set search_path = ''
as $$
begin
  if not exists (
    select 1 from auth.users u join public.profiles p on p.id = u.id
    where u.id = p_actor and u.email_confirmed_at is not null
      and lower(u.email) like '%@example.test'
  ) then raise exception 'Demo identity is unavailable' using errcode = 'P0002'; end if;
end;
$$;

create function ajerni_internal.can_review_demo_identity(p_actor uuid)
returns boolean language sql stable set search_path = ''
as $$
  select exists (
    select 1 from ajerni_internal.demo_identity_reviewers a
    join public.profiles p on p.id = a.profile_id
    where a.profile_id = p_actor and p.role = 'admin'
  )
$$;

create function ajerni_internal.demo_identity_json(c ajerni_internal.demo_identity_cases)
returns jsonb language sql stable set search_path = ''
as $$
  select jsonb_build_object('id',c.id,'scenario',c.scenario,'status',coalesce(c.decision,'pending'))
$$;

create function public.read_demo_identity(p_actor uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  c ajerni_internal.demo_identity_cases%rowtype;
begin
  perform ajerni_internal.require_demo_identity_actor(p_actor);
  select * into c from ajerni_internal.demo_identity_cases where actor_id = p_actor;
  return jsonb_build_object('canReview',ajerni_internal.can_review_demo_identity(p_actor),
    'request',case when found then ajerni_internal.demo_identity_json(c) end);
end;
$$;

create function public.submit_demo_identity(p_actor uuid, p_scenario text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  c ajerni_internal.demo_identity_cases%rowtype;
begin
  perform ajerni_internal.require_demo_identity_actor(p_actor);
  if p_scenario is null or p_scenario not in ('sample_match','sample_incomplete')
    then raise exception 'Invalid simulated evidence' using errcode = '23514'; end if;
  insert into ajerni_internal.demo_identity_cases(actor_id,scenario) values (p_actor,p_scenario)
    on conflict (actor_id) do nothing;
  select * into strict c from ajerni_internal.demo_identity_cases where actor_id = p_actor;
  if c.scenario <> p_scenario then raise exception 'A different case already exists'; end if;
  return ajerni_internal.demo_identity_json(c);
end;
$$;

create function public.list_demo_identity_queue(p_actor uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  perform ajerni_internal.require_demo_identity_actor(p_actor);
  if not ajerni_internal.can_review_demo_identity(p_actor)
    then raise exception 'Reviewer assignment required' using errcode = '42501'; end if;
  return jsonb_build_object('items',coalesce((
    select jsonb_agg(ajerni_internal.demo_identity_json(c) order by c.created_at,c.id)
    from (
      select * from ajerni_internal.demo_identity_cases
      where decision is null and actor_id <> p_actor order by created_at,id limit 20
    ) c
  ),'[]'::jsonb));
end;
$$;

create function public.review_demo_identity(p_actor uuid, p_case uuid, p_decision text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  c ajerni_internal.demo_identity_cases%rowtype;
begin
  perform ajerni_internal.require_demo_identity_actor(p_actor);
  perform 1 from ajerni_internal.demo_identity_reviewers a
    join public.profiles p on p.id = a.profile_id
    where a.profile_id = p_actor and p.role = 'admin' for share of a,p;
  if not found then raise exception 'Reviewer assignment required' using errcode = '42501'; end if;
  if p_decision is null or p_decision not in ('demo_approved','demo_declined')
    then raise exception 'Invalid demo decision' using errcode = '23514'; end if;
  select * into c from ajerni_internal.demo_identity_cases
    where id = p_case and actor_id <> p_actor for update;
  if not found then raise exception 'Demo case not found' using errcode = 'P0002'; end if;
  if c.decision = p_decision and c.reviewer_id = p_actor
    then return ajerni_internal.demo_identity_json(c); end if;
  if c.decision is not null then raise exception 'Case already reviewed'; end if;
  if p_decision = 'demo_approved' and c.scenario <> 'sample_match'
    then raise exception 'Matching demo evidence required' using errcode = '23514'; end if;
  update ajerni_internal.demo_identity_cases
    set decision = p_decision, reviewer_id = p_actor, reviewed_at = clock_timestamp()
    where id = p_case returning * into c;
  return ajerni_internal.demo_identity_json(c);
end;
$$;

revoke all on function ajerni_internal.require_demo_identity_actor(uuid),
  ajerni_internal.can_review_demo_identity(uuid),
  ajerni_internal.demo_identity_json(ajerni_internal.demo_identity_cases)
  from public, anon, authenticated, service_role;
revoke all on function public.read_demo_identity(uuid), public.submit_demo_identity(uuid,text),
  public.list_demo_identity_queue(uuid), public.review_demo_identity(uuid,uuid,text)
  from public, anon, authenticated, service_role;
grant execute on function public.read_demo_identity(uuid), public.submit_demo_identity(uuid,text),
  public.list_demo_identity_queue(uuid), public.review_demo_identity(uuid,uuid,text)
  to service_role;

commit;
