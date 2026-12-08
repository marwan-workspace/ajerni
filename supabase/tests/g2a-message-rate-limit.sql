begin;

insert into auth.users(id) values
  ('be380000-0000-4000-8000-000000000001'),
  ('be380000-0000-4000-8000-000000000002');
insert into public.profiles(id, full_name, role) values
  ('be380000-0000-4000-8000-000000000001','Message limit owner','lessor'),
  ('be380000-0000-4000-8000-000000000002','Message limit inquirer','tenant');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values
  ('be380000-0000-4000-8000-000000000011','be380000-0000-4000-8000-000000000001',
   'First listing','Amman','Synthetic address','rent',350,'available'),
  ('be380000-0000-4000-8000-000000000012','be380000-0000-4000-8000-000000000001',
   'Second listing','Amman','Synthetic address','rent',355,'available');

set local role authenticated;
select set_config('request.jwt.claim.sub','be380000-0000-4000-8000-000000000002',true);
select set_config('fixture.limit.first',public.open_listing_conversation('be380000-0000-4000-8000-000000000011')::text,true);
select set_config('fixture.limit.second',public.open_listing_conversation('be380000-0000-4000-8000-000000000012')::text,true);
do $$
declare
  first_thread uuid := current_setting('fixture.limit.first')::uuid;
  second_thread uuid := current_setting('fixture.limit.second')::uuid;
  original_key uuid := gen_random_uuid();
  original uuid;
begin
  original := public.send_listing_message(first_thread, original_key, 'Original message');
  for n in 1..29 loop
    perform public.send_listing_message(first_thread,gen_random_uuid(),'Fixture message ' || n);
  end loop;
  begin
    perform public.send_listing_message(second_thread,gen_random_uuid(),'Above the limit');
    raise exception 'A new conversation bypassed the sender limit';
  exception when sqlstate 'PT429' then null;
  end;
  if public.send_listing_message(first_thread,original_key,'Original message') is distinct from original then
    raise exception 'Exact retries must succeed during the rate limit';
  end if;
  begin
    perform public.send_listing_message(first_thread,original_key,'A different message');
    raise exception 'A changed retry was accepted' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','be380000-0000-4000-8000-000000000001',true);
select public.send_listing_message(current_setting('fixture.limit.second')::uuid,gen_random_uuid(),'Second participant can reply');

reset role;
update public.listing_messages set created_at = clock_timestamp() - interval '61 seconds'
  where sender_id = 'be380000-0000-4000-8000-000000000002' and body = 'Original message';

set local role authenticated;
select set_config('request.jwt.claim.sub','be380000-0000-4000-8000-000000000002',true);
select public.send_listing_message(current_setting('fixture.limit.second')::uuid,gen_random_uuid(),'A slot expired');

rollback;
