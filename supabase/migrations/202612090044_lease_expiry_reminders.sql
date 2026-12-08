begin;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'offer_received','offer_countered','offer_accepted','offer_rejected','offer_withdrawn',
  'message_received','viewing_requested','viewing_confirmed','viewing_declined',
  'viewing_cancelled','viewing_reminder','contract_version_reviewed','maintenance_requested',
  'maintenance_acknowledged','maintenance_scheduled','maintenance_completed','saved_search_match',
  'lease_expiry_reminder'
));

create table ajerni_internal.lease_expiry_deliveries (
  contract_id uuid not null references public.contracts(id) on delete cascade,
  end_date date not null,
  primary key (contract_id, end_date)
);

alter table ajerni_internal.lease_expiry_deliveries enable row level security;
revoke all on table ajerni_internal.lease_expiry_deliveries from public, anon, authenticated, service_role;

create index contracts_lease_expiry_idx on public.contracts(end_date, id)
  where status = 'active' and agreement_type = 'rent' and end_date is not null;

create function public.dispatch_lease_expiry_reminders(p_limit integer default 50)
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  jordan_today date := (statement_timestamp() at time zone 'Asia/Amman')::date;
  inserted integer;
begin
  if p_limit is null or p_limit not between 1 and 100 then
    raise exception 'Invalid reminder batch limit' using errcode = '23514';
  end if;

  with due as materialized (
    select c.id, c.end_date, c.lessor_id, c.tenant_id
    from public.contracts c
    where c.status = 'active' and c.agreement_type = 'rent'
      and c.start_date <= jordan_today and c.end_date between jordan_today and jordan_today + 7
      and not exists (
        select 1 from ajerni_internal.lease_expiry_deliveries d
        where d.contract_id = c.id and d.end_date = c.end_date
      )
    order by c.end_date, c.id limit p_limit for update of c skip locked
  ), recorded as (
    insert into ajerni_internal.lease_expiry_deliveries(contract_id, end_date)
    select id, end_date from due
    on conflict do nothing
    returning contract_id, end_date
  )
  insert into public.notifications (recipient_id, event_key, kind, resource_id)
  select participant.id,
    'lease-expiry:' || due.id || ':' || to_char(due.end_date, 'YYYY-MM-DD') || ':' || participant.id,
    'lease_expiry_reminder', due.id
  from recorded
  join due on (due.id, due.end_date) = (recorded.contract_id, recorded.end_date)
  cross join lateral (values (due.lessor_id), (due.tenant_id)) as participant(id)
  on conflict (event_key) do nothing;

  get diagnostics inserted = row_count;
  return inserted;
end;
$$;

revoke all on function public.dispatch_lease_expiry_reminders(integer) from public, anon, authenticated;
grant execute on function public.dispatch_lease_expiry_reminders(integer) to service_role;

commit;
