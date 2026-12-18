begin;
insert into auth.users(id) values ('05900000-0000-4000-8000-000000000001');
insert into public.profiles(id,full_name,role)
values ('05900000-0000-4000-8000-000000000001','Search test owner','lessor');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,status,
    rental_price_monthly,sale_price)
values ('05900000-0000-4000-8000-000000000002','05900000-0000-4000-8000-000000000001',
  'Filter boundaries','Amman','Synthetic address','both','available',0.001,999999999999.999);

set local role anon;
do $$
declare
  listing constant uuid := '05900000-0000-4000-8000-000000000002';
  invalid numeric;
begin
  if not exists (
    select from public.search_listing_cards(listing,null,1,null,'sale',999999999999.999,
        999999999999.999,null,null,null,null,null)
    where sale_price = 999999999999.999 and rental_price_monthly = 0.001
  ) then raise exception 'Maximum three-place price did not match'; end if;
  if exists (
    select from public.search_available_properties(listing,null,1,null,'sale',null,
        999999999999.998,null,null,null,null,null)
  ) then raise exception 'Listing over budget by one fils was included'; end if;
  if not exists (
    select from public.search_available_properties(listing,null,1,null,'rent',0.001,
        0.001,null,null,null,null,null)
  ) then raise exception 'One-fils rental did not match'; end if;
  foreach invalid in array array[-0.001,0.0001,350.0000,1000000000000] loop
    begin
      perform public.search_available_properties(listing,null,1,null,'sale',invalid,
          null,null,null,null,null,null);
      raise exception 'Invalid minimum accepted';
    exception when check_violation then null;
    end;
    begin
      perform public.search_listing_cards(listing,null,1,null,'sale',null,
          invalid,null,null,null,null,null);
      raise exception 'Invalid maximum accepted';
    exception when check_violation then null;
    end;
  end loop;
end $$;
rollback;
