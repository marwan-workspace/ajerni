begin;

insert into auth.users(id) values
  ('ea110000-0000-4000-8000-000000000001'), ('ea110000-0000-4000-8000-000000000002'),
  ('ea110000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, role) values
  ('ea110000-0000-4000-8000-000000000001', 'Lease owner', 'lessor'),
  ('ea110000-0000-4000-8000-000000000002', 'Lease resident', 'tenant'),
  ('ea110000-0000-4000-8000-000000000003', 'Lease outsider', 'tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('ea120000-0000-4000-8000-000000000001','ea110000-0000-4000-8000-000000000001',
  'Lease fixture','Amman','Synthetic address','rent',350,'available');

insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,
  start_date,end_date,status)
select id,'ea120000-0000-4000-8000-000000000001',
  'ea110000-0000-4000-8000-000000000001','ea110000-0000-4000-8000-000000000002',
  kind,(350)::numeric, today + starts, today + ends, status
from (select (now() at time zone 'Asia/Amman')::date as today) local_day
cross join (values
  ('ea130000-0000-4000-8000-000000000001'::uuid,'rent'::listing_type,-10,7,'active'::contract_status),
  ('ea130000-0000-4000-8000-000000000002','rent',-10,null,'active'),
  ('ea130000-0000-4000-8000-000000000003','rent',-10,-1,'active'),
  ('ea130000-0000-4000-8000-000000000004','rent',-10,2,'terminated'),
  ('ea130000-0000-4000-8000-000000000005','rent',-10,8,'active'),
  ('ea130000-0000-4000-8000-000000000006','rent',1,6,'active'),
  ('ea130000-0000-4000-8000-000000000007','sale',-10,5,'active'),
  ('ea130000-0000-4000-8000-000000000008','rent',-10,2,'draft')
) as fixtures(id,kind,starts,ends,status);

set local role anon;
do $$ begin
  if has_function_privilege(current_user, 'public.dispatch_lease_expiry_reminders(integer)', 'execute')
    then raise exception 'Anonymous dispatch'; end if;
end $$;

set local role service_role;
do $$ begin
  if public.dispatch_lease_expiry_reminders(1) <> 2 then raise exception 'Expected two deliveries'; end if;
  if public.dispatch_lease_expiry_reminders(100) <> 0 then raise exception 'Retry or ineligible delivery'; end if;
  begin
    perform public.dispatch_lease_expiry_reminders(101);
    raise exception 'Accepted an oversized batch';
  exception when check_violation then null;
  end;
end $$;
reset role;

update public.contracts set end_date = (now() at time zone 'Asia/Amman')::date
where id = 'ea130000-0000-4000-8000-000000000001';

set local role service_role;
do $$ begin
  if public.dispatch_lease_expiry_reminders() <> 2 then raise exception 'Amended date did not notify'; end if;
end $$;
reset role;

update public.contracts set end_date = (now() at time zone 'Asia/Amman')::date + 7
where id = 'ea130000-0000-4000-8000-000000000001';
set local role service_role;
do $$ begin
  if public.dispatch_lease_expiry_reminders() <> 0 then raise exception 'Previously delivered date repeated'; end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','ea110000-0000-4000-8000-000000000002',true);
do $$ begin
  if has_function_privilege(current_user, 'public.dispatch_lease_expiry_reminders(integer)', 'execute')
     or (select count(*) from public.notifications where kind = 'lease_expiry_reminder') <> 2
    then raise exception 'Wrong tenant inbox or dispatch privileges'; end if;
end $$;
select set_config('request.jwt.claim.sub','ea110000-0000-4000-8000-000000000003',true);
do $$ begin
  if exists (select 1 from public.notifications where kind = 'lease_expiry_reminder')
    then raise exception 'Outsider saw a lease reminder'; end if;
end $$;
rollback;
