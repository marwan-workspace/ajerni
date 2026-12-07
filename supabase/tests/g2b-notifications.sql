-- Disposable synthetic fixtures. Apply all migrations first.
begin;

insert into auth.users(id) values
  ('91000000-0000-4000-8000-000000000001'),
  ('91000000-0000-4000-8000-000000000002'),
  ('91000000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,phone_number,role) values
  ('91000000-0000-4000-8000-000000000001','Notification owner','notify-fixture-1','lessor'),
  ('91000000-0000-4000-8000-000000000002','Notification inquirer','notify-fixture-2','tenant'),
  ('91000000-0000-4000-8000-000000000003','Notification outsider','notify-fixture-3','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('92000000-0000-4000-8000-000000000001','91000000-0000-4000-8000-000000000001',
  'Notification listing','Amman','Synthetic address','rent',350,'available');

set local role authenticated;
select set_config('request.jwt.claim.sub','91000000-0000-4000-8000-000000000002',true);
select set_config('fixture.notify_conversation',
  public.open_listing_conversation('92000000-0000-4000-8000-000000000001')::text,true);
select public.send_listing_message(current_setting('fixture.notify_conversation')::uuid,
  '93000000-0000-4000-8000-000000000001','Private synthetic message');
select public.send_listing_message(current_setting('fixture.notify_conversation')::uuid,
  '93000000-0000-4000-8000-000000000001','Private synthetic message');
select set_config('fixture.notify_viewing',public.request_listing_viewing(
  current_setting('fixture.notify_conversation')::uuid,'93000000-0000-4000-8000-000000000002',
  now()+interval '2 days',30::smallint)::text,true);
select set_config('fixture.notify_offer',public.write_rental_offer(
  '93000000-0000-4000-8000-000000000003','create','92000000-0000-4000-8000-000000000001',
  p_monthly_rent => '345',p_starts_on => '2027-04-01')->>'id',true);
do $$
begin
  if exists (select 1 from public.notifications) then
    raise exception 'Actor received the counterpart inbox events';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','91000000-0000-4000-8000-000000000001',true);
do $$
declare
  message_notice uuid;
  first_read timestamptz;
begin
  if (select array_agg(kind order by kind) from public.notifications) is distinct from
     array['message_received','offer_received','viewing_requested']::text[] then
    raise exception 'Missing events or duplicate notification after message retry';
  end if;
  select id into strict message_notice from public.notifications
    where kind = 'message_received' and resource_id = current_setting('fixture.notify_conversation')::uuid;
  first_read := public.read_notification(message_notice);
  if first_read is null or first_read is distinct from public.read_notification(message_notice)
     or (select read_at from public.notifications where id = message_notice) is distinct from first_read then
    raise exception 'Read acknowledgement is not stable';
  end if;
  if has_table_privilege(current_user, 'public.notifications','insert')
     or has_column_privilege(current_user, 'public.notifications','event_key','select')
     or has_column_privilege(current_user, 'public.notifications','read_at','update') then
    raise exception 'Inbox write or internal delivery key access remains enabled';
  end if;
  perform set_config('fixture.notify_owner_item',message_notice::text,true);
end;
$$;

select public.decide_listing_viewing(current_setting('fixture.notify_viewing')::uuid,'confirm');
select public.decide_listing_viewing(current_setting('fixture.notify_viewing')::uuid,'confirm');
select public.write_rental_offer('93000000-0000-4000-8000-000000000004','accept',
  p_offer_id => current_setting('fixture.notify_offer')::uuid,p_expected_revision => 1);
select set_config('fixture.notify_contract',
  public.draft_contract_from_offer(current_setting('fixture.notify_offer')::uuid)::text,true);
select public.record_contract_version_review(
  current_setting('fixture.notify_contract')::uuid,
  (select id from public.contract_versions where contract_id=current_setting('fixture.notify_contract')::uuid),
  'approved','Private synthetic review note');

select set_config('request.jwt.claim.sub','91000000-0000-4000-8000-000000000002',true);
do $$
begin
  if (select array_agg(kind order by kind) from public.notifications) is distinct from
     array['contract_version_reviewed','offer_accepted','viewing_confirmed']::text[] then
    raise exception 'Missing events or repeated viewing notification';
  end if;
  if not exists (select 1 from public.notifications where kind='contract_version_reviewed'
    and resource_id=current_setting('fixture.notify_contract')::uuid and read_at is null) then
    raise exception 'Contract review points to the wrong resource';
  end if;
  begin
    perform public.read_notification(current_setting('fixture.notify_owner_item')::uuid);
    raise exception 'Inquirer acknowledged a notification from the owner inbox' using errcode='XX000';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','91000000-0000-4000-8000-000000000003',true);
do $$
begin
  if exists (select 1 from public.notifications) then
    raise exception 'Outsider saw another profile inbox';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.read_notification(uuid)','execute')
     or has_column_privilege(current_user,'public.notifications','kind','select') then
    raise exception 'Anonymous inbox privilege exists';
  end if;
end;
$$;
rollback;
