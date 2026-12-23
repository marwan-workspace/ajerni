begin;
insert into auth.users(id,email,email_confirmed_at)
select ('aa771111-0000-4000-8000-00000000000'||i)::uuid,'push'||i||'@example.test',now() from generate_series(1,2) i;
insert into public.profiles(id,full_name,role)
select id,'Synthetic owner','lessor' from auth.users where id::text like 'aa771111-%';
set local role authenticated;
do $$
declare device uuid:=gen_random_uuid(); other uuid:=gen_random_uuid();
begin
  if has_schema_privilege(current_user,'ajerni_internal','usage')
    or has_function_privilege(current_user,'public.claim_inbox_alert()','execute')
    or has_function_privilege('anon','public.register_inbox_device(uuid,text,text)','execute') then
    raise exception 'Device privileges'; end if;
  perform set_config('request.jwt.claim.sub','aa771111-0000-4000-8000-000000000001',true);
  perform public.register_inbox_device(device,repeat('a',40),'ios');
  perform public.register_inbox_device(device,repeat('b',40),'ios');
  perform public.register_inbox_device(other,repeat('c',40),'android');
  perform public.remove_inbox_device(other);
  perform set_config('request.jwt.claim.sub','aa771111-0000-4000-8000-000000000002',true);
  perform public.remove_inbox_device(device);
  begin
    perform public.register_inbox_device(device,repeat('d',40),'ios');
    raise check_violation;
  exception when raise_exception then null; end;
  begin
    perform public.register_inbox_device(other,repeat('b',40),'ios');
    raise check_violation;
  exception when raise_exception then null; end;
end $$;
reset role;
insert into public.notifications(recipient_id,event_key,kind,resource_id)
select 'aa771111-0000-4000-8000-000000000001','push-'||i,'message_received',gen_random_uuid() from generate_series(1,2) i;
set local role service_role;
do $$
declare item record;
begin
  select * into strict item from public.claim_inbox_alert();
  if item.device_token<>repeat('b',40) or exists(select from public.claim_inbox_alert()) then
    raise exception 'Unexpected recipient or duplicate'; end if;
  perform public.finish_inbox_alert(item.delivery_id,'retry');
  perform public.finish_inbox_alert(item.delivery_id,'expired');
end $$;
reset role;
do $$ begin
  if (select count(*) from ajerni_internal.inbox_devices where due_at>now())<>1 then raise exception 'Retry lost'; end if;
  update ajerni_internal.inbox_devices set due_at=now();
  perform public.finish_inbox_alert(delivery_id,'expired') from public.claim_inbox_alert();
  if exists(select from ajerni_internal.inbox_devices) then raise exception 'Expired token retained'; end if;
end $$;
rollback;
