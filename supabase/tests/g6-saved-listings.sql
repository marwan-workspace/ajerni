begin;

insert into auth.users(id) values ('ed160000-0000-4000-8000-000000000001'),('ed160000-0000-4000-8000-000000000002');
insert into public.profiles(id,full_name) values
  ('ed160000-0000-4000-8000-000000000001','Fixture owner'),
  ('ed160000-0000-4000-8000-000000000002','Fixture browser');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status) values
  ('ed161000-0000-4000-8000-000000000001','ed160000-0000-4000-8000-000000000001','Favorite fixture','Amman','Private fixture','rent',350,'available'),
  ('ed161000-0000-4000-8000-000000000002','ed160000-0000-4000-8000-000000000001','Draft fixture','Amman','Private draft','rent',350,'draft');

set local role anon;
do $$ begin
  if has_function_privilege(current_user,'public.read_property_favorites(uuid,integer)','execute')
    or has_function_privilege(current_user,'public.save_property_favorite(uuid)','execute') then
    raise exception 'Anonymous users can access favorites';
  end if;
end; $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','ed160000-0000-4000-8000-000000000002',true);
select public.save_property_favorite('ed161000-0000-4000-8000-000000000001');
select public.save_property_favorite('ed161000-0000-4000-8000-000000000001');
do $$ begin
  if (select count(*) from public.read_property_favorites(null,10)) <> 1
    or has_table_privilege(current_user,'public.property_favorites','select') then
    raise exception 'Favorite retry or direct table privacy failed';
  end if;
  begin
    perform public.save_property_favorite('ed161000-0000-4000-8000-000000000002');
    raise exception 'A draft became a favorite' using errcode='XX000';
  exception when no_data_found then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ed160000-0000-4000-8000-000000000001',true);
select public.remove_property_favorite('ed161000-0000-4000-8000-000000000001');
do $$ begin
  if exists(select 1 from public.read_property_favorites(null,10)) then raise exception 'Favorites crossed accounts'; end if;
end; $$;
select public.archive_owned_property('ed161000-0000-4000-8000-000000000001');

select set_config('request.jwt.claim.sub','ed160000-0000-4000-8000-000000000002',true);
do $$ begin
  if exists(select 1 from public.read_property_favorites(null,10)) then
    raise exception 'Archived listing remained visible in favorites';
  end if;
end; $$;
select public.remove_property_favorite('ed161000-0000-4000-8000-000000000001');
select public.remove_property_favorite('ed161000-0000-4000-8000-000000000001');
reset role;
do $$ begin
  if exists(select 1 from public.property_favorites) then raise exception 'Archived favorite could not be removed'; end if;
end; $$;

rollback;
