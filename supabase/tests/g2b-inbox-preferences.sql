begin;

insert into auth.users (id, email, email_confirmed_at) values
  ('be370000-0000-4000-8000-000000000001', 'pref-first@example.test', now()),
  ('be370000-0000-4000-8000-000000000002', 'pref-second@example.test', now());
insert into public.profiles (id, full_name, role, is_verified) values
  ('be370000-0000-4000-8000-000000000001', 'First', 'lessor', true),
  ('be370000-0000-4000-8000-000000000002', 'Second', 'tenant', false);

do $$
begin
  if has_function_privilege('anon', 'public.read_my_notification_preferences()', 'execute')
     or has_function_privilege('anon', 'public.set_my_notification_preferences(boolean,boolean)', 'execute')
     or has_function_privilege('anon','public.set_my_notification_preferences(boolean,boolean,boolean)','execute')
     or has_table_privilege('authenticated', 'ajerni_internal.notification_preferences', 'select,insert,update') then
    raise exception 'Preference access bypasses the self-scoped functions';
  end if;
end;
$$;

insert into public.notifications (recipient_id, event_key, kind, resource_id) values
  ('be370000-0000-4000-8000-000000000001', 'prefs:existing', 'viewing_reminder', gen_random_uuid());

set local role authenticated;
select set_config('request.jwt.claim.sub','be370000-0000-4000-8000-000000000001',true);
do $$
begin
  if public.read_my_notification_preferences() is distinct from '{"viewingReminders":true,"savedSearchAlerts":true,"paymentDueReminders":true}'::jsonb then
    raise exception 'Existing accounts do not default to opted in';
  end if;
  begin
    perform public.set_my_notification_preferences(null, true);
    raise exception 'An incomplete preference update succeeded';
  exception when check_violation then null;
  end;
end;
$$;
select public.set_my_notification_preferences(false, false, false);
select public.set_my_notification_preferences(false, false);
do $$ begin
  if public.read_my_notification_preferences() is distinct from '{"viewingReminders":false,"savedSearchAlerts":false,"paymentDueReminders":false}'::jsonb then
    raise exception 'Legacy update changed payment reminders';
  end if;
end; $$;

select set_config('request.jwt.claim.sub','be370000-0000-4000-8000-000000000002',true);
do $$
begin
  if public.read_my_notification_preferences() is distinct from '{"viewingReminders":true,"savedSearchAlerts":true,"paymentDueReminders":true}'::jsonb then
    raise exception 'Another account inherited the first account preferences';
  end if;
end;
$$;
reset role;

insert into public.notifications (recipient_id, event_key, kind, resource_id) values
  ('be370000-0000-4000-8000-000000000001', 'prefs:muted-payment', 'payment_due_reminder', gen_random_uuid()),
  ('be370000-0000-4000-8000-000000000001', 'prefs:muted-reminder', 'viewing_reminder', gen_random_uuid()),
  ('be370000-0000-4000-8000-000000000001', 'prefs:muted-search', 'saved_search_match', gen_random_uuid()),
  ('be370000-0000-4000-8000-000000000001', 'prefs:mandatory', 'viewing_confirmed', gen_random_uuid()),
  ('be370000-0000-4000-8000-000000000002', 'prefs:second', 'viewing_reminder', gen_random_uuid());

set local role authenticated;
select set_config('request.jwt.claim.sub','be370000-0000-4000-8000-000000000001',true);
select public.set_my_notification_preferences(false, true);
reset role;
insert into public.notifications (recipient_id, event_key, kind, resource_id) values
  ('be370000-0000-4000-8000-000000000001', 'prefs:resumed-search', 'saved_search_match', gen_random_uuid()),
  ('be370000-0000-4000-8000-000000000001', 'prefs:still-muted', 'viewing_reminder', gen_random_uuid());

do $$
begin
  if (select array_agg(event_key order by event_key) from public.notifications where event_key like 'prefs:%')
    is distinct from array['prefs:existing','prefs:mandatory','prefs:resumed-search','prefs:second'] then
    raise exception 'Unexpected optional delivery, or an existing or mandatory notice was lost';
  end if;
end;
$$;

rollback;
