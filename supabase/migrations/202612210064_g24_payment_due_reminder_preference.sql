begin;

-- Adds a "payment due reminders" toggle alongside the existing viewing and
-- saved-search preferences. No notification kind feeds this yet: tenancy
-- doesn't track real rent due dates, so this is preference storage only
-- until that lands.
alter table ajerni_internal.notification_preferences
  add column payment_due_reminders boolean not null default true;

create or replace function public.read_my_notification_preferences()
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'viewingReminders', coalesce(p.viewing_reminders, true),
    'savedSearchAlerts', coalesce(p.saved_search_alerts, true),
    'paymentDueReminders', coalesce(p.payment_due_reminders, true)
  )
  from public.profiles a
  left join ajerni_internal.notification_preferences p on p.profile_id = a.id
  where a.id = auth.uid()
$$;

create or replace function public.set_my_notification_preferences(
  p_viewing_reminders boolean,
  p_saved_search_alerts boolean,
  p_payment_due_reminders boolean
)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_viewing_reminders is null or p_saved_search_alerts is null or p_payment_due_reminders is null then
    raise exception 'All preferences must be specified' using errcode = '23514';
  end if;
  perform 1 from public.profiles where id = actor for key share;
  if not found then
    raise exception 'Profile not initialized' using errcode = 'P0002';
  end if;

  insert into ajerni_internal.notification_preferences
    (profile_id, viewing_reminders, saved_search_alerts, payment_due_reminders)
  values (actor, p_viewing_reminders, p_saved_search_alerts, p_payment_due_reminders)
  on conflict (profile_id) do update set
    viewing_reminders = excluded.viewing_reminders,
    saved_search_alerts = excluded.saved_search_alerts,
    payment_due_reminders = excluded.payment_due_reminders;
  return jsonb_build_object(
    'viewingReminders', p_viewing_reminders,
    'savedSearchAlerts', p_saved_search_alerts,
    'paymentDueReminders', p_payment_due_reminders
  );
end;
$$;

drop function if exists public.set_my_notification_preferences(boolean, boolean);

revoke all on function public.set_my_notification_preferences(boolean, boolean, boolean) from public, anon, authenticated;
grant execute on function public.set_my_notification_preferences(boolean, boolean, boolean) to authenticated;

commit;
