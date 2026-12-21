begin;

-- Preserve older mobile clients. A partial update never resets rent reminders.
create function public.set_my_notification_preferences(p_viewing_reminders boolean, p_saved_search_alerts boolean)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_viewing_reminders is null or p_saved_search_alerts is null then
    raise exception 'Both preferences must be specified' using errcode = '23514';
  end if;
  perform 1 from public.profiles where id = actor for key share;
  if not found then
    raise exception 'Profile not initialized' using errcode = 'P0002';
  end if;

  insert into ajerni_internal.notification_preferences (profile_id, viewing_reminders, saved_search_alerts)
  values (actor, p_viewing_reminders, p_saved_search_alerts)
  on conflict (profile_id) do update set
    viewing_reminders = excluded.viewing_reminders,
    saved_search_alerts = excluded.saved_search_alerts;
  return public.read_my_notification_preferences();
end;
$$;

revoke all on function public.set_my_notification_preferences(boolean, boolean) from public, anon, authenticated;
grant execute on function public.set_my_notification_preferences(boolean, boolean) to authenticated;

commit;
