-- Populate the old schema before the upgrade. Guard against any real project.
begin;
select 'ajerni_disposable_fixture'::regnamespace;
insert into auth.users(id) values
  ('05700000-0000-4000-8000-000000000001'),
  ('05700000-0000-4000-8000-000000000002');
insert into public.profiles(id,full_name,role) values
  ('05700000-0000-4000-8000-000000000001','Precision owner','lessor'),
  ('05700000-0000-4000-8000-000000000002','Precision tenant','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,
    rental_price_monthly,sale_price,security_deposit,status)
values ('05700000-0000-4000-8000-000000000003','05700000-0000-4000-8000-000000000001',
    'Precision upgrade','Amman','Fixture','both',350.25,999999999999.99,375.01,'rented');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,
    monthly_rent,start_date,end_date,status)
values ('05700000-0000-4000-8000-000000000004','05700000-0000-4000-8000-000000000003',
    '05700000-0000-4000-8000-000000000001','05700000-0000-4000-8000-000000000002',
    'rent',4203.00,350.25,current_date-30,current_date+335,'active');
commit;
