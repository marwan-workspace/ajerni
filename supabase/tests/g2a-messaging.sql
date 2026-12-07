-- Disposable synthetic data only. Run the baseline and migrations first.
begin;

insert into auth.users(id) values
  ('51000000-0000-4000-8000-000000000001'),
  ('51000000-0000-4000-8000-000000000002'),
  ('51000000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, phone_number, role) values
  ('51000000-0000-4000-8000-000000000001','Messaging owner','message-fixture-1','lessor'),
  ('51000000-0000-4000-8000-000000000002','Messaging inquirer','message-fixture-2','tenant'),
  ('51000000-0000-4000-8000-000000000003','Messaging outsider','message-fixture-3','tenant');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values
  ('52000000-0000-4000-8000-000000000001','51000000-0000-4000-8000-000000000001',
   'Messaging listing','Amman','Synthetic address','rent',350,'available'),
  ('52000000-0000-4000-8000-000000000002','51000000-0000-4000-8000-000000000001',
   'Messaging draft','Amman','Synthetic address','rent',350,'draft');

set local role authenticated;
select set_config('request.jwt.claim.sub','51000000-0000-4000-8000-000000000002',true);
do $$
declare
  thread uuid;
  sent uuid;
  request_key uuid := '53000000-0000-4000-8000-000000000001';
begin
  thread := public.open_listing_conversation('52000000-0000-4000-8000-000000000001');
  if thread is null or thread is distinct from public.open_listing_conversation('52000000-0000-4000-8000-000000000001') then
    raise exception 'Opening a listing created duplicate threads';
  end if;
  sent := public.send_listing_message(thread, request_key, 'Synthetic first message');
  if sent is null or sent is distinct from public.send_listing_message(thread, request_key, 'Synthetic first message') then
    raise exception 'Retry created a duplicate message';
  end if;
  begin
    perform public.send_listing_message(thread, request_key, 'Changed content');
    raise exception 'Conflicting retry was not rejected' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.open_listing_conversation('52000000-0000-4000-8000-000000000002');
    raise exception 'Opened a conversation for a draft' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  perform set_config('fixture.conversation', thread::text, true);
end;
$$;

select set_config('request.jwt.claim.sub','51000000-0000-4000-8000-000000000001',true);
do $$
declare
  thread uuid := current_setting('fixture.conversation')::uuid;
begin
  if not exists (select 1 from public.listing_messages where conversation_id=thread and body='Synthetic first message') then
    raise exception 'Owner cannot read a message from their conversation';
  end if;
  perform public.send_listing_message(thread,'53000000-0000-4000-8000-000000000002','Synthetic reply');
  if (select count(id) from public.listing_messages where conversation_id=thread) <> 2
     or (select body from public.listing_messages where conversation_id=thread order by message_no desc limit 1) <> 'Synthetic reply' then
    raise exception 'Message order or sender visibility is incorrect';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','51000000-0000-4000-8000-000000000003',true);
do $$
begin
  if exists (select 1 from public.listing_conversations)
     or exists (select 1 from public.listing_messages)
     or has_table_privilege(current_user,'public.listing_messages','insert') then
    raise exception 'Outsider has direct conversation or message access';
  end if;
  begin
    perform public.send_listing_message(current_setting('fixture.conversation')::uuid,
      '53000000-0000-4000-8000-000000000003','Outsider fixture');
    raise exception 'Outsider can send into the conversation' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.send_listing_message(uuid,uuid,text)','execute')
     or has_column_privilege(current_user,'public.listing_messages','body','select') then
    raise exception 'Anonymous message privilege exists';
  end if;
end;
$$;
rollback;
