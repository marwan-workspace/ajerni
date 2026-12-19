begin;

insert into auth.users (id) values
  ('62000000-0000-4000-8000-000000000001'),
  ('62000000-0000-4000-8000-000000000002');
insert into public.profiles (id, full_name) values
  ('62000000-0000-4000-8000-000000000001', 'First search fixture'),
  ('62000000-0000-4000-8000-000000000002', 'Second search fixture');

set local role anon;
do $$
begin
  if has_function_privilege(current_user, 'public.read_saved_searches(uuid,integer)', 'execute')
      or has_table_privilege(current_user, 'public.saved_searches', 'select') then
    raise exception 'Anonymous caller can access saved searches';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', '62000000-0000-4000-8000-000000000001', true);
do $$
declare
  first_id constant uuid := '62000000-0000-4000-8000-000000000010';
  next_id constant uuid := '62000000-0000-4000-8000-000000000011';
begin
  if has_table_privilege(current_user, 'public.saved_searches', 'select,insert,update,delete') then
    raise exception 'Search table can be accessed without scoped commands';
  end if;
  perform public.put_saved_search(first_id, 'Initial', ' Amman ', 'rent', 350.251, 400.501);
  if not exists (select 1 from public.read_saved_searches(null, 1)
      where id = first_id and min_price_jod = '350.251' and max_price_jod = '400.501')
  then raise exception 'Saved price bounds lost fils'; end if;
  begin
    perform public.put_saved_search(first_id, 'Invalid', null, 'rent', 350.2511, null);
    raise exception 'Sub-fils search accepted';
  exception when check_violation then null;
  end;
  perform public.put_saved_search(first_id, 'Renamed', ' Amman ', 'rent', 350.250, 400.50);
  perform public.put_saved_search(next_id, 'All listings', null, null, null, null);
  if (select count(*) from public.read_saved_searches(null, 51)) <> 2
     or not exists (select 1 from public.read_saved_searches(null, 1)
                    where id = first_id and name = 'Renamed' and city = 'Amman'
                    and min_price_jod = '350.250' and max_price_jod = '400.50')
     or not exists (select 1 from public.read_saved_searches(first_id, 1) where id = next_id) then
    raise exception 'Saved search updates, exact prices or paging were incorrect';
  end if;
  begin
    perform public.put_saved_search(first_id, 'Invalid', null, null, 100, null);
    raise exception 'Price without purpose was accepted';
  exception when check_violation then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub', '62000000-0000-4000-8000-000000000002', true);
do $$
declare
  first_id constant uuid := '62000000-0000-4000-8000-000000000010';
begin
  if exists (select 1 from public.read_saved_searches(null, 51)) then
    raise exception 'A different account read private searches';
  end if;
  perform public.remove_saved_search(first_id);
  perform public.put_saved_search(first_id, 'Other account', null, 'sale', null, null);
  if (select name from public.read_saved_searches(null, 51)) <> 'Other account' then
    raise exception 'A client-controlled ID conflicted across accounts';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '62000000-0000-4000-8000-000000000001', true);
do $$
declare
  first_id constant uuid := '62000000-0000-4000-8000-000000000010';
begin
  if (select name from public.read_saved_searches(null, 1)) <> 'Renamed' then
    raise exception 'The other account modified the original search';
  end if;
  perform public.remove_saved_search(first_id);
  perform public.remove_saved_search(first_id);
  if (select count(*) from public.read_saved_searches(null, 51)) <> 1 then
    raise exception 'Search removal was not safe to repeat';
  end if;
end;
$$;

rollback;
