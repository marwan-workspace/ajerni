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
do $$
declare
  request_id uuid := current_setting('fixture.maintenance')::uuid;
  key uuid := 'ed174000-0000-4000-8000-000000000010';
  version uuid;
  snapshot jsonb;
begin
  perform public.assign_maintenance_coordinator(request_id,key,null,'tenant');
  perform public.assign_maintenance_coordinator(request_id,key,null,'tenant');
  snapshot := public.list_maintenance_assignments(request_id,null);
  version := (snapshot->>'latestEventId')::uuid;
  if snapshot->>'coordinator' is distinct from 'tenant' or jsonb_array_length(snapshot->'events')<>1 then
    raise exception 'Assignment or retry history was wrong';
  end if;
  begin
    perform public.assign_maintenance_coordinator(request_id,gen_random_uuid(),null,'lessor');
    raise exception 'Outdated assignment was accepted' using errcode='XX000';
  exception when raise_exception then null;
  end;

  perform set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000002',true);
  if public.list_maintenance_assignments(request_id,null)->>'mayAssign' is distinct from 'false' then
    raise exception 'Tenant was allowed to change the coordinator';
  end if;
  begin
    perform public.assign_maintenance_coordinator(request_id,gen_random_uuid(),version,'lessor');
    raise exception 'Tenant updated the coordinator' using errcode='XX000';
  exception when no_data_found then null;
  end;

  perform set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000003',true);
  begin
    perform public.list_maintenance_assignments(request_id,null);
    raise exception 'Outsider saw private maintenance assignments' using errcode='XX000';
  exception when no_data_found then null;
  end;

  perform set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000001',true);
  perform public.assign_maintenance_coordinator(request_id,gen_random_uuid(),version,null);
  snapshot := public.list_maintenance_assignments(request_id,null);
  if snapshot->>'coordinator' is not null or jsonb_array_length(snapshot->'events')<>2
     or jsonb_array_length(public.list_maintenance_assignments(request_id,2)->'events')<>1 then
    raise exception 'Cleared assignment or history cursor was wrong';
  end if;
end;
$$;

select public.advance_maintenance_request(current_setting('fixture.maintenance')::uuid,'ed173000-0000-4000-8000-000000000006','completed',null,null);
do $$
declare
  request_id uuid := current_setting('fixture.maintenance')::uuid;
  assignment jsonb := public.list_maintenance_assignments(request_id,null);
begin
  if assignment->>'mayAssign' is distinct from 'false' then
    raise exception 'Completed maintenance assignment still writable';
  end if;
  begin
    perform public.assign_maintenance_coordinator(request_id,gen_random_uuid(),
      (assignment->>'latestEventId')::uuid,'lessor');
    raise exception 'Completed request accepted a new assignment' using errcode='XX000';
  exception when raise_exception then null;
  end;
end;
$$;

reset role;
do $$ begin
  if has_table_privilege('authenticated','ajerni_internal.maintenance_photos','select,insert,update,delete')
     or has_function_privilege('authenticated','public.store_maintenance_photo(uuid,uuid,uuid,text,text)','execute')
     or has_function_privilege('anon','public.read_maintenance_photo(uuid,uuid)','execute') then
    raise exception 'Maintenance photo permissions are too broad';
  end if;
end; $$;

set local role service_role;
do $$
declare
  request_id uuid := current_setting('fixture.maintenance')::uuid;
  owner_id uuid := 'ed170000-0000-4000-8000-000000000001';
  key uuid := 'ed174000-0000-4000-8000-000000000001';
  source_hash text := repeat('b',64);
  webp text := encode(decode('524946460400000057454250','hex'),'base64');
  photo uuid;
begin
  photo := public.store_maintenance_photo(owner_id,request_id,key,source_hash,webp);
  if photo is distinct from public.store_maintenance_photo(owner_id,request_id,key,source_hash,webp) then
    raise exception 'Photo replay did not return the saved ID';
  end if;
  perform set_config('fixture.maintenance_photo',photo::text,true);

  begin
    perform public.store_maintenance_photo(owner_id,request_id,key,repeat('c',64),webp);
    raise exception 'A request key accepted a different image' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.store_maintenance_photo('ed170000-0000-4000-8000-000000000003',request_id,gen_random_uuid(),source_hash,webp);
    raise exception 'Outsider was attributed a maintenance photo' using errcode='XX000';
  exception when no_data_found then null;
  end;
  for slot in 2..8 loop
    perform public.store_maintenance_photo(owner_id,request_id,gen_random_uuid(),source_hash,webp);
  end loop;
  begin
    perform public.store_maintenance_photo(owner_id,request_id,gen_random_uuid(),source_hash,webp);
    raise exception 'Maintenance photo cap was skipped' using errcode='XX000';
  exception when raise_exception then null;
  end;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000003',true);
do $$
declare
  request_id uuid := current_setting('fixture.maintenance')::uuid;
begin
  if public.read_maintenance_photo(request_id,current_setting('fixture.maintenance_photo')::uuid) is not null then
    raise exception 'Outsider read a private maintenance photo';
  end if;
  begin
    perform public.list_maintenance_photos(request_id);
    raise exception 'Outsider listed maintenance photos' using errcode='XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.prepare_maintenance_photo(request_id,gen_random_uuid(),repeat('a',64));
    raise exception 'Outsider prepared a maintenance photo' using errcode='XX000';
  exception when no_data_found then null;
  end;
end;
$$;

reset role;
update public.contracts set status='completed' where id='ed172000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub','ed170000-0000-4000-8000-000000000002',true);
do $$ begin
  if public.read_maintenance_photo(current_setting('fixture.maintenance')::uuid,current_setting('fixture.maintenance_photo')::uuid) is null
    or public.list_maintenance_photos(current_setting('fixture.maintenance')::uuid)->>'canUpload' is distinct from 'false' then
    raise exception 'Completed agreement lost photo read access or accepted uploads';
  end if;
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
