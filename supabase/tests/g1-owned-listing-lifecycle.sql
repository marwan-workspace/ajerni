begin;

insert into auth.users(id) values ('ed110000-0000-4000-8000-000000000001'),('ed110000-0000-4000-8000-000000000002');
insert into public.profiles(id,full_name,role) values
  ('ed110000-0000-4000-8000-000000000001','Fixture owner','lessor'),
  ('ed110000-0000-4000-8000-000000000002','Fixture tenant','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status) values
  ('ed120000-0000-4000-8000-000000000001','ed110000-0000-4000-8000-000000000001','Fixture available','Amman','Private fixture','rent',350,'available'),
  ('ed120000-0000-4000-8000-000000000002','ed110000-0000-4000-8000-000000000001','Fixture draft','Amman','Private draft','rent',350,'draft'),
  ('ed120000-0000-4000-8000-000000000003','ed110000-0000-4000-8000-000000000001','Fixture reserved','Amman','Private reserved','rent',350,'reserved');

set local role anon;
do $$ begin
  if has_function_privilege(current_user,'public.read_owned_properties(uuid,uuid,public.property_status,integer)','execute')
    or has_function_privilege(current_user,'public.unpublish_owned_property(uuid)','execute')
    or has_function_privilege(current_user,'public.unarchive_owned_property(uuid)','execute')
    or has_function_privilege(current_user,'public.archive_owned_property(uuid)','execute') then
    raise exception 'Anonymous users can manage ownership';
  end if;
end; $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','ed110000-0000-4000-8000-000000000002',true);
select set_config('fixture.lifecycle_thread',public.open_listing_conversation('ed120000-0000-4000-8000-000000000001')::text,true);
select set_config('fixture.lifecycle_viewing',public.request_listing_viewing(current_setting('fixture.lifecycle_thread')::uuid,
  'ed130000-0000-4000-8000-000000000001',now()+interval '2 hours',30::smallint)::text,true);
do $$ begin
  if exists(select 1 from public.read_owned_properties(null,null,null,10)) then raise exception 'Non-owner saw private listings'; end if;
  begin
    perform public.archive_owned_property('ed120000-0000-4000-8000-000000000001');
    raise exception 'Non-owner archived a listing' using errcode='XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.unpublish_owned_property('ed120000-0000-4000-8000-000000000001');
    raise exception 'Non-owner unpublished a listing' using errcode='XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.unarchive_owned_property('ed120000-0000-4000-8000-000000000001');
    raise exception 'Non-owner unarchived a listing' using errcode='XX000';
  exception when no_data_found then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ed110000-0000-4000-8000-000000000001',true);
do $$ begin
  if (select count(*) from public.read_owned_properties(null,null,null,10)) <> 3
    or not exists(select 1 from public.read_owned_properties(null,null,'draft',10) where address_line='Private draft') then
    raise exception 'Owner listing projection failed';
  end if;
  begin
    perform public.archive_owned_property('ed120000-0000-4000-8000-000000000001');
    raise exception 'A future appointment did not block archive' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.unpublish_owned_property('ed120000-0000-4000-8000-000000000001');
    raise exception 'A future appointment did not block unpublish' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.archive_owned_property('ed120000-0000-4000-8000-000000000003');
    raise exception 'A reservation did not block archive' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.unpublish_owned_property('ed120000-0000-4000-8000-000000000003');
    raise exception 'A reservation did not block unpublish' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;
select public.decide_listing_viewing(current_setting('fixture.lifecycle_viewing')::uuid,'cancel');

select set_config('request.jwt.claim.sub','ed110000-0000-4000-8000-000000000002',true);
select set_config('fixture.lifecycle_offer',public.write_rental_offer('ed130000-0000-4000-8000-000000000002','create',
  'ed120000-0000-4000-8000-000000000001',p_monthly_rent => '350',p_starts_on => current_date+7)->>'id',true);
select set_config('request.jwt.claim.sub','ed110000-0000-4000-8000-000000000001',true);
do $$ begin
  begin
    perform public.archive_owned_property('ed120000-0000-4000-8000-000000000001');
    raise exception 'An open offer did not block archive' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.unpublish_owned_property('ed120000-0000-4000-8000-000000000001');
    raise exception 'An open offer did not block unpublish' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;
select public.write_rental_offer('ed130000-0000-4000-8000-000000000003','reject',
  p_offer_id => current_setting('fixture.lifecycle_offer')::uuid,p_expected_revision => 1);
select public.archive_owned_property('ed120000-0000-4000-8000-000000000001');
select public.archive_owned_property('ed120000-0000-4000-8000-000000000001');
select public.archive_owned_property('ed120000-0000-4000-8000-000000000002');
do $$ begin
  if (select count(*) from public.read_owned_properties(null,null,'archived',10)) <> 2 then
    raise exception 'Archived listings were not retained in the owner view';
  end if;
end; $$;

select set_config('request.jwt.claim.sub','ed110000-0000-4000-8000-000000000002',true);
do $$ begin
  if exists(select 1 from public.properties where id='ed120000-0000-4000-8000-000000000001') then
    raise exception 'Archived listing remains visible publicly';
  end if;
  begin
    perform public.request_listing_viewing(current_setting('fixture.lifecycle_thread')::uuid,
      'ed130000-0000-4000-8000-000000000004',now()+interval '3 hours',30::smallint);
    raise exception 'Archived listing allowed a fresh appointment' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ed110000-0000-4000-8000-000000000001',true);
select public.unarchive_owned_property('ed120000-0000-4000-8000-000000000001');
select public.unarchive_owned_property('ed120000-0000-4000-8000-000000000001');
reset role;
update public.properties set status='available' where id='ed120000-0000-4000-8000-000000000002';
set local role authenticated;
select public.unpublish_owned_property('ed120000-0000-4000-8000-000000000002');
select public.unpublish_owned_property('ed120000-0000-4000-8000-000000000002');
do $$ begin
  if (select count(*) from public.read_owned_properties(null,null,'draft',10)) <> 2 then
    raise exception 'Reopened listings must stay private drafts';
  end if;
end; $$;
rollback;
