-- Disposable synthetic fixtures. Never run against hosted Supabase.
begin;
insert into auth.users(id) values
  ('c1100000-0000-4000-8000-000000000001'),
  ('c1100000-0000-4000-8000-000000000002'),
  ('c1100000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,phone_number,role) values
  ('c1100000-0000-4000-8000-000000000001','Race owner','race-fixture-1','lessor'),
  ('c1100000-0000-4000-8000-000000000002','Race inquirer one','race-fixture-2','tenant'),
  ('c1100000-0000-4000-8000-000000000003','Race inquirer two','race-fixture-3','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('c1200000-0000-4000-8000-000000000001','c1100000-0000-4000-8000-000000000001',
  'Concurrent state fixture','Amman','Synthetic address','rent',350,'available');

set local role authenticated;
select set_config('request.jwt.claim.sub','c1100000-0000-4000-8000-000000000002',true);
select public.write_rental_offer('c1300000-0000-4000-8000-000000000001','create',
  'c1200000-0000-4000-8000-000000000001',p_monthly_rent => '350',p_starts_on => current_date + 10);
select public.request_listing_viewing(public.open_listing_conversation('c1200000-0000-4000-8000-000000000001'),
  'c1400000-0000-4000-8000-000000000001',now() + interval '2 days',30::smallint);

select set_config('request.jwt.claim.sub','c1100000-0000-4000-8000-000000000003',true);
select public.write_rental_offer('c1300000-0000-4000-8000-000000000002','create',
  'c1200000-0000-4000-8000-000000000001',p_monthly_rent => '352',p_starts_on => current_date + 10);
select public.request_listing_viewing(public.open_listing_conversation('c1200000-0000-4000-8000-000000000001'),
  'c1400000-0000-4000-8000-000000000002',now() + interval '2 days 15 minutes',30::smallint);
commit;
