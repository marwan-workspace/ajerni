-- Disposable synthetic data only. Run the baseline and migrations first.
begin;

insert into auth.users(id) values
  ('61000000-0000-4000-8000-000000000001'),
  ('61000000-0000-4000-8000-000000000002'),
  ('61000000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, phone_number, role) values
  ('61000000-0000-4000-8000-000000000001','Viewing owner','viewing-fixture-1','lessor'),
  ('61000000-0000-4000-8000-000000000002','First inquirer','viewing-fixture-2','tenant'),
  ('61000000-0000-4000-8000-000000000003','Second inquirer','viewing-fixture-3','tenant');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values
  ('62000000-0000-4000-8000-000000000001','61000000-0000-4000-8000-000000000001',
   'Viewing listing one','Amman','Synthetic address','rent',350,'available'),
  ('62000000-0000-4000-8000-000000000002','61000000-0000-4000-8000-000000000001',
   'Viewing listing two','Amman','Synthetic address','rent',350,'available');

set local role authenticated;
select set_config('request.jwt.claim.sub','61000000-0000-4000-8000-000000000002',true);
do $$
declare
  thread uuid;
  booking uuid;
  request_key uuid := '63000000-0000-4000-8000-000000000001';
  start_time timestamptz := now() + interval '2 days';
begin
  thread := public.open_listing_conversation('62000000-0000-4000-8000-000000000001');
  booking := public.request_listing_viewing(thread, request_key, start_time, 30::smallint);
  if booking is null or booking is distinct from public.request_listing_viewing(thread, request_key, start_time, 30::smallint) then
    raise exception 'Viewing request retry did not preserve the booking';
  end if;
  begin
    perform public.request_listing_viewing(thread, request_key, start_time, 45::smallint);
    raise exception 'Mismatched viewing retry was not rejected' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.decide_listing_viewing(booking, 'confirm');
    raise exception 'Inquirer confirmed the viewing' using errcode = 'XX000';
  exception when insufficient_privilege then null;
  end;
  perform set_config('fixture.viewing_one', booking::text, true);
end;
$$;

select set_config('request.jwt.claim.sub','61000000-0000-4000-8000-000000000003',true);
do $$
declare
  thread uuid;
  booking uuid;
begin
  if exists (select 1 from public.viewing_appointments) then
    raise exception 'Unrelated inquirer can see a viewing';
  end if;
  begin
    perform public.decide_listing_viewing(current_setting('fixture.viewing_one')::uuid, 'cancel');
    raise exception 'Unrelated inquirer cancelled a viewing' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  thread := public.open_listing_conversation('62000000-0000-4000-8000-000000000002');
  booking := public.request_listing_viewing(thread,'63000000-0000-4000-8000-000000000002',
      now() + interval '2 days 15 minutes',30::smallint);
  perform set_config('fixture.viewing_two', booking::text, true);
end;
$$;

select set_config('request.jwt.claim.sub','61000000-0000-4000-8000-000000000001',true);
do $$
declare
  first uuid := current_setting('fixture.viewing_one')::uuid;
  second uuid := current_setting('fixture.viewing_two')::uuid;
begin
  perform public.decide_listing_viewing(first,'confirm');
  perform public.decide_listing_viewing(first,'confirm');
  begin
    perform public.decide_listing_viewing(second,'confirm');
    raise exception 'Owner confirmed overlapping appointments' using errcode = 'XX000';
  exception when exclusion_violation then null;
  end;
  perform public.decide_listing_viewing(first,'cancel');
  perform public.decide_listing_viewing(second,'confirm');
  if (select status from public.viewing_appointments where id=first) <> 'cancelled'
     or (select status from public.viewing_appointments where id=second) <> 'confirmed'
     or (select changed_by from public.viewing_appointments where id=second) <> auth.uid() then
    raise exception 'Viewing state, calendar release, or decision actor is incorrect';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.decide_listing_viewing(uuid,text)','execute')
     or has_column_privilege(current_user,'public.viewing_appointments','starts_at','select') then
    raise exception 'Anonymous viewing privilege exists';
  end if;
end;
$$;
rollback;
