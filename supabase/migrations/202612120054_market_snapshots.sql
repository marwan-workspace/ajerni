-- Approved aggregate observations and model coefficients only. No raw listings.
create table ajerni_internal.market_snapshots (
  revision text primary key check (revision ~ '^[a-f0-9]{64}$'),
  document jsonb not null check (
    jsonb_typeof(document) = 'object' and document @> '{"schema":1}'::jsonb
    and jsonb_typeof(document -> 'models') is not distinct from 'object'
    and octet_length(document::text) < 500000
  ),
  active boolean not null default false,
  imported_at timestamptz not null default now()
);
create unique index market_one_active on ajerni_internal.market_snapshots (active) where active;
alter table ajerni_internal.market_snapshots enable row level security;
revoke all on ajerni_internal.market_snapshots from public, anon, authenticated, service_role;

create function public.ajerni_market_snapshot()
returns jsonb language sql stable security definer set search_path = '' as $$
  select document || jsonb_build_object('revision',revision)
  from ajerni_internal.market_snapshots where active
$$;
revoke all on function public.ajerni_market_snapshot() from public, anon, authenticated;
grant execute on function public.ajerni_market_snapshot() to service_role;
notify pgrst, 'reload schema';
