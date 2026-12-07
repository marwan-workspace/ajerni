begin;

insert into auth.users(id) values
  ('ed170000-0000-4000-8000-000000000001'),('ed170000-0000-4000-8000-000000000002'),('ed170000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,role) values
  ('ed170000-0000-4000-8000-000000000001','Maintenance owner','lessor'),
  ('ed170000-0000-4000-8000-000000000002','Maintenance tenant','tenant'),
  ('ed170000-0000-4000-8000-000000000003','Maintenance outsider','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status) values
  ('ed171000-0000-4000-8000-000000000001','ed170000-0000-4000-8000-000000000001','Maintenance fixture','Amman','Synthetic address','rent',350,'rented');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,status) values
  ('ed172000-0000-4000-8000-000000000001','ed171000-0000-4000-8000-000000000001','ed170000-0000-4000-8000-000000000001',
   'ed170000-0000-4000-8000-000000000002','rent',350,current_date-1,'active');

set local role authenticated;
select set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000002',true);
select set_config('fixture.maintenance',public.submit_maintenance_request('ed172000-0000-4000-8000-000000000001',
  'ed173000-0000-4000-8000-000000000001',' Fixture leak ','Synthetic sink note','routine')::text,true);
do $$ begin
  if public.submit_maintenance_request('ed172000-0000-4000-8000-000000000001','ed173000-0000-4000-8000-000000000001',
    'Fixture leak','Synthetic sink note','routine') is distinct from current_setting('fixture.maintenance')::uuid then
    raise exception 'Submission retry created another request';
  end if;
  begin
    perform public.advance_maintenance_request(current_setting('fixture.maintenance')::uuid,
      'ed173000-0000-4000-8000-000000000002','acknowledged',null,null);
    raise exception 'Tenant performed an owner transition' using errcode='XX000';
  exception when no_data_found then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000003',true);
do $$ begin
  if exists(select 1 from public.maintenance_requests) or exists(select 1 from public.maintenance_events) then
    raise exception 'Outsider saw maintenance';
  end if;
end; $$;

select set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000001',true);
do $$ begin
  if not exists(select 1 from public.notifications where kind='maintenance_requested' and resource_id=current_setting('fixture.maintenance')::uuid) then
    raise exception 'Owner did not receive the private request notification';
  end if;
  begin
    perform public.advance_maintenance_request(current_setting('fixture.maintenance')::uuid,
       'ed173000-0000-4000-8000-000000000003','completed',null,null);
    raise exception 'Owner skipped maintenance steps' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;
select public.advance_maintenance_request(current_setting('fixture.maintenance')::uuid,'ed173000-0000-4000-8000-000000000004','acknowledged',null,null);
select public.advance_maintenance_request(current_setting('fixture.maintenance')::uuid,'ed173000-0000-4000-8000-000000000005','scheduled',now()+interval '2 hours','Synthetic note');
select public.advance_maintenance_request(current_setting('fixture.maintenance')::uuid,'ed173000-0000-4000-8000-000000000005','scheduled',now()+interval '2 hours','Synthetic note');
select public.advance_maintenance_request(current_setting('fixture.maintenance')::uuid,'ed173000-0000-4000-8000-000000000006','completed',null,null);

reset role;
update public.contracts set status='completed' where id='ed172000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000002',true);
do $$ begin
  if (select array_agg(status order by sequence) from public.maintenance_events) is distinct from
    array['submitted','acknowledged','scheduled','completed']::text[]
    or (select count(*) from public.notifications where resource_id=current_setting('fixture.maintenance')::uuid) <> 3 then
    raise exception 'Maintenance history or inbox replay is inconsistent';
  end if;
  begin
    perform public.submit_maintenance_request('ed172000-0000-4000-8000-000000000001',
      'ed173000-0000-4000-8000-000000000007','Fixture follow-up','Synthetic follow-up','urgent');
    raise exception 'An inactive contract accepted a new issue' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;

rollback;
