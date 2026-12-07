-- Disposable synthetic fixtures. Apply all migrations first.
begin;

insert into auth.users(id) values
  ('ad110000-0000-4000-8000-000000000001'),('ad110000-0000-4000-8000-000000000002'),
  ('ad110000-0000-4000-8000-000000000003'),('ad110000-0000-4000-8000-000000000004'),
  ('ad110000-0000-4000-8000-000000000005');
insert into public.profiles(id,full_name,role) values
  ('ad110000-0000-4000-8000-000000000001','Appeal listing owner','lessor'),
  ('ad110000-0000-4000-8000-000000000002','Appeal reporter','tenant'),
  ('ad110000-0000-4000-8000-000000000003','Initial reviewer','tenant'),
  ('ad110000-0000-4000-8000-000000000004','Appeal reviewer','tenant'),
  ('ad110000-0000-4000-8000-000000000005','Unassigned admin','admin');
insert into ajerni_internal.listing_report_reviewers(profile_id) values
  ('ad110000-0000-4000-8000-000000000001'),('ad110000-0000-4000-8000-000000000002'),
  ('ad110000-0000-4000-8000-000000000003'),('ad110000-0000-4000-8000-000000000004');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('ad120000-0000-4000-8000-000000000001','ad110000-0000-4000-8000-000000000001',
  'Appeal fixture','Amman','Synthetic address','rent',350,'available');
insert into public.listing_reports(id,property_id,reporter_id,request_id,reason,details) values
  ('ad130000-0000-4000-8000-000000000001','ad120000-0000-4000-8000-000000000001','ad110000-0000-4000-8000-000000000002',
   'ad140000-0000-4000-8000-000000000001','suspected_fraud','Synthetic original evidence'),
  ('ad130000-0000-4000-8000-000000000002','ad120000-0000-4000-8000-000000000001','ad110000-0000-4000-8000-000000000002',
   'ad140000-0000-4000-8000-000000000002','other',null);

set local role anon;
do $$ begin
  if has_function_privilege(current_user,'public.submit_listing_report_appeal(uuid,text)','execute')
     or has_function_privilege(current_user,'public.list_listing_report_appeal_queue(text,uuid,integer)','execute')
     or has_function_privilege(current_user,'public.decide_listing_report_appeal(uuid,text,text)','execute') then
    raise exception 'Anonymous users can access appeal actions';
  end if;
end; $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','ad110000-0000-4000-8000-000000000001',true);
do $$ begin
  if exists(select 1 from public.list_listing_report_queue('submitted',null,10)) then
    raise exception 'A reviewer saw a report on their own listing';
  end if;
  begin
    perform public.decide_listing_report('ad130000-0000-4000-8000-000000000001','dismissed','Owner decision');
    raise exception 'A reviewer decided a report on their own listing' using errcode='XX000';
  exception when no_data_found then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ad110000-0000-4000-8000-000000000002',true);
do $$ begin
  begin
    perform public.submit_listing_report_appeal('ad130000-0000-4000-8000-000000000001','Premature appeal');
    raise exception 'A submitted report was eligible for appeal' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ad110000-0000-4000-8000-000000000003',true);
select public.decide_listing_report('ad130000-0000-4000-8000-000000000001','dismissed','Initial dismissal');
select public.decide_listing_report('ad130000-0000-4000-8000-000000000002','dismissed','Second dismissal');

select set_config('request.jwt.claim.sub','ad110000-0000-4000-8000-000000000002',true);
select public.submit_listing_report_appeal('ad130000-0000-4000-8000-000000000001','  Additional synthetic evidence  ');
select public.submit_listing_report_appeal('ad130000-0000-4000-8000-000000000001','Additional synthetic evidence');
select public.submit_listing_report_appeal('ad130000-0000-4000-8000-000000000002','A second appeal');
do $$ begin
  if (select count(*) from public.listing_report_appeals where status='submitted') <> 2
     or has_column_privilege(current_user,'public.listing_report_appeals','grounds','select')
     or has_table_privilege(current_user,'public.listing_report_appeals','update') then
    raise exception 'Appeal receipt or column permissions failed';
  end if;
  if exists(select 1 from public.list_listing_report_appeal_queue('submitted',null,10)) then
    raise exception 'Reviewer saw their own appeal in the staff queue';
  end if;
  begin
    perform public.submit_listing_report_appeal('ad130000-0000-4000-8000-000000000001','Changed grounds');
    raise exception 'Conflicting appeal retry was accepted' using errcode='XX000';
  exception when raise_exception then null;
  end;
end; $$;

do $$
declare
  ineligible uuid;
  target uuid := 'ad130000-0000-4000-8000-000000000001';
begin
  foreach ineligible in array array['ad110000-0000-4000-8000-000000000001'::uuid,
      'ad110000-0000-4000-8000-000000000002','ad110000-0000-4000-8000-000000000003'] loop
    perform set_config('request.jwt.claim.sub',ineligible::text,true);
    if exists(select 1 from public.list_listing_report_appeal_queue('submitted',null,10)) then
      raise exception 'A conflicted reviewer saw the appeals';
    end if;
    begin
      perform public.decide_listing_report_appeal(target,'escalated','Conflicted decision');
      raise exception 'A conflicted reviewer decided an appeal' using errcode='XX000';
    exception when no_data_found then null;
    end;
  end loop;
end;
$$;

select set_config('request.jwt.claim.sub','ad110000-0000-4000-8000-000000000005',true);
do $$ begin
  if exists(select 1 from public.listing_report_appeals) then raise exception 'Outsider saw a private receipt'; end if;
  begin
    perform public.list_listing_report_appeal_queue('submitted',null,10);
    raise exception 'Unassigned admin saw the appeal queue' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end; $$;

select set_config('request.jwt.claim.sub','ad110000-0000-4000-8000-000000000004',true);
do $$
declare
  target uuid := 'ad130000-0000-4000-8000-000000000001';
begin
  if not exists(select 1 from public.list_listing_report_appeal_queue('submitted',null,1) where report_id=target
      and report_details='Synthetic original evidence' and dismissal_rationale='Initial dismissal'
      and grounds='Additional synthetic evidence') then raise exception 'Independent reviewer did not receive appeal evidence'; end if;
  perform public.decide_listing_report_appeal(target,'escalated','Independent decision');
  perform public.decide_listing_report_appeal(target,'escalated',' Independent decision ');
  begin
    perform public.decide_listing_report_appeal(target,'dismissal_confirmed','Changed outcome');
    raise exception 'Conflicting decision retry was accepted' using errcode='XX000';
  exception when raise_exception then null;
  end;
  if not exists(select 1 from public.list_listing_report_queue('escalated',null,10) where id=target
      and reviewed_by=auth.uid() and rationale='Independent decision') then
    raise exception 'Successful appeal did not surface in the main queue';
  end if;
  perform public.decide_listing_report_appeal('ad130000-0000-4000-8000-000000000002',
    'dismissal_confirmed','Original evidence remains insufficient');
end;
$$;

select set_config('request.jwt.claim.sub','ad110000-0000-4000-8000-000000000002',true);
select public.submit_listing_report_appeal('ad130000-0000-4000-8000-000000000001','Additional synthetic evidence');
do $$ begin
  if not exists(select 1 from public.listing_reports where id='ad130000-0000-4000-8000-000000000002' and status='dismissed')
     or (select count(*) from public.listing_report_appeals where status in ('escalated','dismissal_confirmed')) <> 2 then
    raise exception 'Reporter did not see both final outcomes';
  end if;
end; $$;

reset role;
do $$ begin
  if (select count(*) from ajerni_internal.listing_report_appeal_decisions) <> 2
     or (select count(*) from ajerni_internal.listing_report_decisions where decision='dismissed') <> 2
     or (select status from public.properties where id='ad120000-0000-4000-8000-000000000001') <> 'available' then
    raise exception 'Appeal changed the original decision record or the listing';
  end if;
end; $$;

rollback;
