begin;

insert into auth.users (id)
select ('63000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
from generate_series(1, 6) n;
insert into public.profiles (id, full_name)
select id, 'Search alert fixture' from auth.users where id::text like '63000000-%';
update public.profiles set role = 'lessor', is_verified = true
where id = '63000000-0000-4000-8000-000000000001';

insert into public.saved_searches
  (profile_id,id,name,city,purpose,min_price_jod,max_price_jod,alerts_enabled)
values
  ('63000000-0000-4000-8000-000000000001','63000000-0000-4000-8000-000000000010','Own listing',null,null,null,null,true),
  ('63000000-0000-4000-8000-000000000002','63000000-0000-4000-8000-000000000010','Rent equality','Amman','rent',350.250,350.250,true),
  ('63000000-0000-4000-8000-000000000002','63000000-0000-4000-8000-000000000011','Second match',null,null,null,null,true),
  ('63000000-0000-4000-8000-000000000003','63000000-0000-4000-8000-000000000010','Sale equality','Amman','sale',42000.50,42000.50,true),
  ('63000000-0000-4000-8000-000000000004','63000000-0000-4000-8000-000000000010','Wrong city','Irbid',null,null,null,true),
  ('63000000-0000-4000-8000-000000000005','63000000-0000-4000-8000-000000000010','Over budget','Amman','rent',null,350.24,true);
insert into public.saved_searches (profile_id,id,name)
values ('63000000-0000-4000-8000-000000000006','63000000-0000-4000-8000-000000000010','Default disabled');
insert into public.properties (id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,sale_price,status)
values ('63000000-0000-4000-8000-000000000020','63000000-0000-4000-8000-000000000001',
        'Matching listing','Amman','Synthetic private address','both',350.250,42000.50,'draft');

do $$
begin
  if exists (select 1 from public.notifications where resource_id = '63000000-0000-4000-8000-000000000020') then
    raise exception 'A draft generated a saved search alert';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', '63000000-0000-4000-8000-000000000001', true);
do $$
begin
  if not public.publish_property('63000000-0000-4000-8000-000000000020') then
    raise exception 'Verified listing publication failed';
  end if;
  if exists (select 1 from public.notifications where resource_id = '63000000-0000-4000-8000-000000000020') then
    raise exception 'Publisher received a self-alert or read private recipient notices';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '63000000-0000-4000-8000-000000000002', true);
do $$
begin
  if (select count(id) from public.notifications where kind = 'saved_search_match'
      and resource_id = '63000000-0000-4000-8000-000000000020') <> 1 then
    raise exception 'Matching two subscriptions should produce exactly one inbox notice';
  end if;
  perform public.set_saved_search_alerts('63000000-0000-4000-8000-000000000010', false);
  perform public.set_saved_search_alerts('63000000-0000-4000-8000-000000000010', false);
  perform public.set_saved_search_alerts('63000000-0000-4000-8000-000000000011', false);
  perform public.put_saved_search('63000000-0000-4000-8000-000000000010',
    'Renamed', 'Amman', 'rent', 350.250, 350.250);
  if exists (select 1 from public.read_saved_searches(null, 51) where alerts_enabled) then
    raise exception 'Renaming a disabled search re-enabled alerts';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '63000000-0000-4000-8000-000000000004', true);
do $$
begin
  begin
    perform public.set_saved_search_alerts('63000000-0000-4000-8000-000000000011', true);
    raise exception 'An outsider modified another account search';
  exception when no_data_found then null;
  end;
end;
$$;

reset role;
update public.properties set status = 'draft' where id = '63000000-0000-4000-8000-000000000020';
update public.properties set status = 'available' where id = '63000000-0000-4000-8000-000000000020';
insert into public.properties (id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('63000000-0000-4000-8000-000000000021','63000000-0000-4000-8000-000000000001',
        'After opt-out','Amman','Synthetic private address','rent',350.250,'available');

do $$
begin
  if (select array_agg(recipient_id order by recipient_id) from public.notifications where kind = 'saved_search_match'
      and resource_id = '63000000-0000-4000-8000-000000000020') is distinct from array[
        '63000000-0000-4000-8000-000000000002'::uuid, '63000000-0000-4000-8000-000000000003'::uuid
      ] then raise exception 'Recipients or republication deduplication were incorrect'; end if;
  if exists (select 1 from public.notifications where resource_id = '63000000-0000-4000-8000-000000000021') then
    raise exception 'Disabled or mismatched searches received alerts'; end if;
  if has_function_privilege('anon', 'public.set_saved_search_alerts(uuid,boolean)', 'execute')
      or has_function_privilege('authenticated', 'ajerni_internal.notify_saved_search_match()', 'execute') then
    raise exception 'Untrusted principals can call privileged alert functions';
  end if;
end;
$$;

rollback;
