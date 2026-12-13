-- Labeled relevance fixtures exercise actual public result filtering.
begin;

insert into auth.users(id) values ('ed920000-0000-4000-8000-000000000001');
insert into public.profiles(id,full_name,role)
values ('ed920000-0000-4000-8000-000000000001','Search evaluation owner','lessor');

insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,
  rental_price_monthly,sale_price,status)
select id,'ed920000-0000-4000-8000-000000000001',label,city,'Synthetic address',
  purpose,rent,sale,status
from (values
  ('ed930000-0000-4000-8000-000000000001'::uuid,'Relevant rental lower','Amman','rent'::listing_type,260,null::numeric,'available'::property_status),
  ('ed930000-0000-4000-8000-000000000002','Relevant rental upper','Amman','rent',390,null,'available'),
  ('ed930000-0000-4000-8000-000000000003','Over budget rental','Amman','rent',390.01,null,'available'),
  ('ed930000-0000-4000-8000-000000000004','Rental missing AC','Amman','rent',300,null,'available'),
  ('ed930000-0000-4000-8000-000000000005','Archived rental','Amman','rent',300,null,'archived'),
  ('ed930000-0000-4000-8000-000000000006','Relevant Karak sale','Karak','sale',null,92500.75,'available'),
  ('ed930000-0000-4000-8000-000000000007','Over budget sale','Karak','sale',null,92500.76,'available'),
  ('ed930000-0000-4000-8000-000000000008','Sale without parking','Karak','sale',null,91000,'available')
) as fixtures(id,label,city,purpose,rent,sale,status);

insert into ajerni_internal.listing_discovery(property_id,neighborhood,amenities)
select id,
  case when city='Amman' then 'الصويفية' end,
  case
    when title='Rental missing AC' or title='Sale without parking' then array[]::text[]
    when city='Amman' then array['air_conditioning']
    else array['parking']
  end
from public.properties where owner_id='ed920000-0000-4000-8000-000000000001';

set local role anon;
do $$
declare
  actual uuid[];
begin
  select array_agg(id order by id) into actual
  from public.search_available_properties(null,null,20,null,'rent',260,390,'Sweifieh',
    array['air_conditioning'],null,null,null);
  if actual is distinct from array['ed930000-0000-4000-8000-000000000001',
                                 'ed930000-0000-4000-8000-000000000002']::uuid[]
  then raise exception 'Rental relevance or visibility mismatch: %', actual; end if;

  select array_agg(id order by id) into actual
  from public.search_available_properties(null,null,20,'Karak','sale',null,92500.75,null,
    array['parking'],null,null,null);
  if actual is distinct from array['ed930000-0000-4000-8000-000000000006']::uuid[]
  then raise exception 'Sale relevance mismatch: %', actual; end if;
end;
$$;
rollback;
