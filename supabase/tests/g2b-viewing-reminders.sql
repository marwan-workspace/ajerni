-- Disposable synthetic fixtures. Apply all migrations first.
begin;

insert into auth.users(id) values
  ('af110000-0000-4000-8000-000000000001'),
  ('af110000-0000-4000-8000-000000000002'),
  ('af110000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, role) values
  ('af110000-0000-4000-8000-000000000001','Reminder owner','lessor'),
  ('af110000-0000-4000-8000-000000000002','Reminder inquirer','tenant'),
  ('af110000-0000-4000-8000-000000000003','Reminder outsider','tenant');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values ('af120000-0000-4000-8000-000000000001','af110000-0000-4000-8000-000000000001',
  'Reminder listing','Amman','Synthetic address','rent',350,'available');

set local role authenticated;
select set_config('request.jwt.claim.sub','af110000-0000-4000-8000-000000000002',true);
select set_config('fixture.reminder_conversation',
  public.open_listing_conversation('af120000-0000-4000-8000-000000000001')::text,true);
do $$
begin
  if has_function_privilege(current_user, 'public.dispatch_viewing_reminders(integer)', 'execute')
     or has_column_privilege(current_user, 'public.viewing_appointments','reminder_sent_at','select')
     or has_column_privilege(current_user, 'public.viewing_appointments','reminder_sent_at','update') then
    raise exception 'A mobile user has access to reminder dispatch state';
  end if;
end;
$$;
set local role anon;
do $$
begin
  if has_function_privilege(current_user, 'public.dispatch_viewing_reminders(integer)', 'execute') then
    raise exception 'An anonymous user can dispatch reminders';
  end if;
end;
$$;
reset role;

insert into public.viewing_appointments (id,request_id,conversation_id,owner_id,inquirer_id,
  starts_at,ends_at,duration_minutes,status,changed_by)
select id,id,current_setting('fixture.reminder_conversation')::uuid,
  'af110000-0000-4000-8000-000000000001','af110000-0000-4000-8000-000000000002',
  now()+time_offset,now()+time_offset+interval '15 minutes',15,status,
  'af110000-0000-4000-8000-000000000001'
from (values
  ('af130000-0000-4000-8000-000000000001'::uuid,interval '10 minutes','confirmed'),
  ('af130000-0000-4000-8000-000000000002',interval '30 minutes','confirmed'),
  ('af130000-0000-4000-8000-000000000003',interval '24 hours','confirmed'),
  ('af130000-0000-4000-8000-000000000004',interval '-30 minutes','confirmed'),
  ('af130000-0000-4000-8000-000000000005',interval '10 minutes','requested'),
  ('af130000-0000-4000-8000-000000000006',interval '10 minutes','cancelled'),
  ('af130000-0000-4000-8000-000000000007',interval '10 minutes','declined')
) as rows(id,time_offset,status);

set local role service_role;
do $$
begin
  begin
    perform public.dispatch_viewing_reminders(101);
    raise exception 'Unbounded reminder batch was accepted';
  exception when check_violation then null;
  end;
  if public.dispatch_viewing_reminders(1) <> 2 then
    raise exception 'A single due appointment should create two reminders';
  end if;
end;
$$;
reset role;
do $$
begin
  if not exists(select 1 from public.viewing_appointments where id='af130000-0000-4000-8000-000000000001'
      and reminder_sent_at is not null) then
    raise exception 'Oldest due appointment did not run first';
  end if;
end;
$$;

set local role service_role;
do $$
begin
  if public.dispatch_viewing_reminders(100) <> 2 then raise exception 'Unexpected reminder eligibility'; end if;
  if public.dispatch_viewing_reminders(100) <> 0 then raise exception 'Retry duplicated a reminder'; end if;
end;
$$;

set local role authenticated;
do $$
begin
  if (select count(*) from public.notifications where kind='viewing_reminder') <> 2 then
    raise exception 'Inquirer should see one reminder per due appointment';
  end if;
end;
$$;
select set_config('request.jwt.claim.sub','af110000-0000-4000-8000-000000000001',true);
do $$
begin
  if (select count(*) from public.notifications where kind='viewing_reminder' and read_at is null) <> 2 then
    raise exception 'Owner should see one reminder per due appointment';
  end if;
end;
$$;
select set_config('request.jwt.claim.sub','af110000-0000-4000-8000-000000000003',true);
do $$
begin
  if exists(select 1 from public.notifications where kind='viewing_reminder') then
    raise exception 'Outsider saw participant reminders';
  end if;
end;
$$;

rollback;
