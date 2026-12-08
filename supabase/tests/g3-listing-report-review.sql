-- Disposable synthetic fixtures. Apply all migrations first.
begin;

insert into auth.users(id) values
  ('ae110000-0000-4000-8000-000000000001'),
  ('ae110000-0000-4000-8000-000000000002'),
  ('ae110000-0000-4000-8000-000000000003'),
  ('ae110000-0000-4000-8000-000000000004');
insert into public.profiles(id,full_name,role) values
  ('ae110000-0000-4000-8000-000000000001','Listing owner','lessor'),
  ('ae110000-0000-4000-8000-000000000002','Reporter','tenant'),
  ('ae110000-0000-4000-8000-000000000003','Assigned reviewer','tenant'),
  ('ae110000-0000-4000-8000-000000000004','Unassigned admin','admin');
insert into ajerni_internal.listing_report_reviewers(profile_id) values
  ('ae110000-0000-4000-8000-000000000003');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status) values
  ('ae120000-0000-4000-8000-000000000001','ae110000-0000-4000-8000-000000000001',
   'Public fixture','Amman','Synthetic address','rent',350,'available'),
  ('ae120000-0000-4000-8000-000000000002','ae110000-0000-4000-8000-000000000001',
   'Private fixture','Amman','Synthetic address','rent',350,'draft');

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.submit_listing_report(uuid,uuid,text,text)','execute')
     or has_function_privilege(current_user,'public.list_listing_report_queue(text,uuid,integer)','execute') then
    raise exception 'An anonymous role can use reporting functions';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','ae110000-0000-4000-8000-000000000002',true);
select set_config('fixture.listing_report',public.submit_listing_report('ae120000-0000-4000-8000-000000000001',
  'ae130000-0000-4000-8000-000000000001','suspected_fraud','  Synthetic evidence  ')::text,true);
do $$
begin
  if public.submit_listing_report('ae120000-0000-4000-8000-000000000001',
     'ae130000-0000-4000-8000-000000000001','suspected_fraud','Synthetic evidence')
     is distinct from current_setting('fixture.listing_report')::uuid then raise exception 'Report retry changed its ID'; end if;
  if not exists(select 1 from public.listing_reports where id=current_setting('fixture.listing_report')::uuid and status='submitted')
     or has_column_privilege(current_user,'public.listing_reports','details','select')
     or has_table_privilege(current_user,'public.listing_reports','update') then
    raise exception 'Receipt visibility or report integrity failed';
  end if;
  begin
    perform public.submit_listing_report('ae120000-0000-4000-8000-000000000001',
      'ae130000-0000-4000-8000-000000000001','other',null);
    raise exception 'Conflicting report retry passed' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.submit_listing_report('ae120000-0000-4000-8000-000000000002',
      'ae130000-0000-4000-8000-000000000002','other',null);
    raise exception 'Draft listing accepted a report' using errcode='XX000';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','ae110000-0000-4000-8000-000000000001',true);
do $$
begin
  if exists(select 1 from public.listing_reports) then raise exception 'Listing owner can see another user report'; end if;
  begin
    perform public.submit_listing_report('ae120000-0000-4000-8000-000000000001',
       'ae130000-0000-4000-8000-000000000003','other',null);
    raise exception 'Listing owner reported their own listing' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','ae110000-0000-4000-8000-000000000004',true);
do $$
begin
  if public.has_listing_moderation_access() then raise exception 'Unassigned admin has staff access'; end if;
  begin
    perform public.list_listing_report_queue('submitted',null,5);
    raise exception 'Unassigned admin can access queue' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.decide_listing_report(current_setting('fixture.listing_report')::uuid,'dismissed','Synthetic reason');
    raise exception 'Unassigned admin can decide a report' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','ae110000-0000-4000-8000-000000000003',true);
select set_config('fixture.reviewer_report',public.submit_listing_report('ae120000-0000-4000-8000-000000000001',
  'ae130000-0000-4000-8000-000000000004','other','Synthetic reviewer report')::text,true);
do $$
declare
  report uuid := current_setting('fixture.listing_report')::uuid;
begin
  if not public.has_listing_moderation_access() then raise exception 'Assigned reviewer has no staff access'; end if;
  if (select count(*) from public.list_listing_report_queue('submitted',null,5)) <> 1
     or not exists (select 1 from public.list_listing_report_queue('submitted',null,5)
       where id=report and details='Synthetic evidence') then raise exception 'Queue projection or conflict of interest failed'; end if;
  begin
    perform public.decide_listing_report(current_setting('fixture.reviewer_report')::uuid,'dismissed','Synthetic reason');
    raise exception 'Reviewer decided their own report' using errcode='XX000';
  exception when no_data_found then null;
  end;
  perform public.decide_listing_report(report,'escalated',' Needs further review ');
  perform public.decide_listing_report(report,'escalated','Needs further review');
  begin
    perform public.decide_listing_report(report,'dismissed','Changed outcome');
    raise exception 'Conflicting review retry passed' using errcode='XX000';
  exception when raise_exception then null;
  end;
  if not exists (select 1 from public.list_listing_report_queue('escalated',null,5) where id=report
      and reviewed_by=auth.uid() and rationale='Needs further review' and reviewed_at is not null) then
    raise exception 'Review queue has no attributable audit record';
  end if;
end;
$$;

reset role;
update ajerni_internal.listing_report_reviewers set revoked_at=now()
  where profile_id='ae110000-0000-4000-8000-000000000003';
do $$
begin
  if (select count(*) from ajerni_internal.listing_report_decisions) <> 1
     or (select status from public.properties where id='ae120000-0000-4000-8000-000000000001') <> 'available' then
    raise exception 'Triage was duplicated or changed the listing';
  end if;
end;
$$;
set local role authenticated;
do $$
begin
  if public.has_listing_moderation_access()
     or has_function_privilege('anon', 'public.has_listing_moderation_access()', 'execute') then
    raise exception 'Revoked or anonymous actor has staff access';
  end if;
  begin
    perform public.list_listing_report_queue('escalated',null,5);
    raise exception 'Revoked reviewer can read the queue' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;
select set_config('request.jwt.claim.sub','ae110000-0000-4000-8000-000000000002',true);
do $$
begin
  if not exists(select 1 from public.listing_reports where id=current_setting('fixture.listing_report')::uuid and status='escalated') then
    raise exception 'Reporter receipt did not reflect escalation';
  end if;
end;
$$;

rollback;
