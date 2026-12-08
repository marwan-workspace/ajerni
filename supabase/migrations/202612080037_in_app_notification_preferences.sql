begin;

create table ajerni_internal.notification_preferences (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  viewing_reminders boolean not null,
  saved_search_alerts boolean not null
);
alter table ajerni_internal.notification_preferences enable row level security;
revoke all on table ajerni_internal.notification_preferences from public, anon, authenticated;

create function public.read_my_notification_preferences()
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'viewingReminders', coalesce(p.viewing_reminders, true),
    'savedSearchAlerts', coalesce(p.saved_search_alerts, true)
  )
  from public.profiles a
  left join ajerni_internal.notification_preferences p on p.profile_id = a.id
  where a.id = auth.uid()
$$;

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
  return jsonb_build_object(
    'viewingReminders', p_viewing_reminders, 'savedSearchAlerts', p_saved_search_alerts
  );
end;
$$;

create function ajerni_internal.apply_notification_preferences()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  allowed boolean;
begin
  select case new.kind when 'viewing_reminder' then viewing_reminders else saved_search_alerts end
  into allowed from ajerni_internal.notification_preferences
  where profile_id = new.recipient_id;
  if allowed is false then return null; end if;
  return new;
end;
$$;

create trigger inbox_optional_delivery before insert on public.notifications
  for each row when (new.kind in ('viewing_reminder', 'saved_search_match'))
  execute function ajerni_internal.apply_notification_preferences();

revoke all on function public.read_my_notification_preferences() from public, anon, authenticated;
revoke all on function public.set_my_notification_preferences(boolean, boolean) from public, anon, authenticated;
revoke all on function ajerni_internal.apply_notification_preferences() from public, anon, authenticated;
grant execute on function public.read_my_notification_preferences() to authenticated;
grant execute on function public.set_my_notification_preferences(boolean, boolean) to authenticated;

commit;
