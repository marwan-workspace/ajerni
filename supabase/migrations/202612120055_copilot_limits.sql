-- No question, prompt, answer, key or profile data is stored here.
create table ajerni_internal.copilot_budgets (
  day_utc date not null,
  scope text not null,
  requests integer not null check (requests between 1 and 100),
  primary key(day_utc,scope)
);
alter table ajerni_internal.copilot_budgets enable row level security;
revoke all on ajerni_internal.copilot_budgets from public,anon,authenticated,service_role;

create function public.ajerni_reserve_copilot_call(p_actor uuid)
returns boolean language plpgsql volatile security definer set search_path = '' as $$
declare
  today date := (now() at time zone 'UTC')::date;
  actor_bucket text := encode(sha256(convert_to(p_actor::text || ':' || (today - date '2000-01-01')::text, 'UTF8')), 'hex');
begin
  if p_actor is null then return false; end if;
  -- Serialize only the optional provider budget. Never hold this lock during inference.
  perform pg_advisory_xact_lock(5501, today - date '2000-01-01');
  delete from ajerni_internal.copilot_budgets where day_utc < today;
  if exists (select 1 from ajerni_internal.copilot_budgets
     where day_utc=today and ((scope='all' and requests>=100) or (scope=actor_bucket and requests>=12)))
     then return false; end if;
  insert into ajerni_internal.copilot_budgets as b(day_utc,scope,requests)
  values(today,'all',1),(today,actor_bucket,1)
  on conflict(day_utc,scope) do update set requests=b.requests+1;
  return true;
end $$;
revoke all on function public.ajerni_reserve_copilot_call(uuid) from public,anon,authenticated;
grant execute on function public.ajerni_reserve_copilot_call(uuid) to service_role;
notify pgrst,'reload schema';
