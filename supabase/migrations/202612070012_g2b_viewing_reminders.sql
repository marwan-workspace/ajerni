begin;

alter table public.viewing_appointments add column reminder_sent_at timestamptz;
create index viewing_appointments_due_reminder_idx
  on public.viewing_appointments (starts_at, id)
  where status = 'confirmed' and reminder_sent_at is null;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'offer_received', 'offer_countered', 'offer_accepted', 'offer_rejected', 'offer_withdrawn',
  'message_received', 'viewing_requested', 'viewing_confirmed', 'viewing_declined',
  'viewing_cancelled', 'viewing_reminder', 'contract_version_reviewed'
));

create function public.dispatch_viewing_reminders(p_limit integer default 50)
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  run_at timestamptz := statement_timestamp();
  inserted integer;
begin
  if p_limit is null or p_limit not between 1 and 100 then
    raise exception 'Invalid reminder batch limit' using errcode = '23514';
  end if;

  with due as (
    select id from public.viewing_appointments
    where status = 'confirmed' and reminder_sent_at is null
      and starts_at > run_at and starts_at <= run_at + interval '1 hour'
    order by starts_at, id limit p_limit for update skip locked
  ), dispatched as (
    update public.viewing_appointments as viewing set reminder_sent_at = run_at
    from due where viewing.id = due.id
    returning viewing.id, viewing.owner_id, viewing.inquirer_id
  )
  insert into public.notifications (recipient_id, event_key, kind, resource_id)
  select participant.id, 'viewing-reminder:' || viewing.id || ':' || participant.id,
    'viewing_reminder', viewing.id
  from dispatched as viewing
  cross join lateral (values (viewing.owner_id), (viewing.inquirer_id)) as participant(id)
  on conflict (event_key) do nothing;

  get diagnostics inserted = row_count;
  return inserted;
end;
$$;

revoke all on function public.dispatch_viewing_reminders(integer) from public, anon, authenticated;
grant execute on function public.dispatch_viewing_reminders(integer) to service_role;

commit;
