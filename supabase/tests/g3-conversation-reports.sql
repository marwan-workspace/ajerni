-- Disposable reports, roles, and synthetic conversation evidence.
begin;

insert into auth.users(id) values
  ('f7100000-0000-4000-8000-000000000001'),('f7100000-0000-4000-8000-000000000002'),
  ('f7100000-0000-4000-8000-000000000003'),('f7100000-0000-4000-8000-000000000004');
insert into public.profiles(id,full_name,phone_number,role) values
  ('f7100000-0000-4000-8000-000000000001','Synthetic owner','report-fixture-1','lessor'),
  ('f7100000-0000-4000-8000-000000000002','Synthetic tenant','report-fixture-2','tenant'),
  ('f7100000-0000-4000-8000-000000000003','Synthetic reviewer','report-fixture-3','tenant'),
  ('f7100000-0000-4000-8000-000000000004','Synthetic outsider','report-fixture-4','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('f7200000-0000-4000-8000-000000000001','f7100000-0000-4000-8000-000000000001',
  'Synthetic listing','Amman','Fixture address','rent',300,'available');
insert into ajerni_internal.conversation_report_reviewers(profile_id) values
  ('f7100000-0000-4000-8000-000000000001'),('f7100000-0000-4000-8000-000000000003');
insert into ajerni_internal.listing_report_reviewers(profile_id) values ('f7100000-0000-4000-8000-000000000004');

set local role authenticated;
select set_config('request.jwt.claim.sub','f7100000-0000-4000-8000-000000000002',true);
select set_config('fixture.report_thread',public.open_listing_conversation('f7200000-0000-4000-8000-000000000001')::text,true);
select set_config('fixture.own_report_message',public.send_listing_message(
  current_setting('fixture.report_thread')::uuid,gen_random_uuid(),'Synthetic tenant reply')::text,true);

select set_config('request.jwt.claim.sub','f7100000-0000-4000-8000-000000000001',true);
select set_config('fixture.report_message',public.send_listing_message(
  current_setting('fixture.report_thread')::uuid,gen_random_uuid(),'Synthetic counterpart evidence')::text,true);

select set_config('request.jwt.claim.sub','f7100000-0000-4000-8000-000000000002',true);
do $$
declare
  thread uuid := current_setting('fixture.report_thread')::uuid;
  message uuid := current_setting('fixture.report_message')::uuid;
  report_key uuid := 'f7300000-0000-4000-8000-000000000001';
  report_id uuid;
begin
  report_id := public.submit_conversation_report(thread,'message',message,report_key,'other',' Synthetic details ');
  if report_id is distinct from public.submit_conversation_report(thread,'message',message,report_key,'other','Synthetic details') then
    raise exception 'A repeated report was duplicated';
  end if;
  perform set_config('fixture.reported_conversation',report_id::text,true);
  perform public.submit_conversation_report(thread,'account',null,gen_random_uuid(),'suspected_fraud',null);
  if (select count(*) from public.list_conversation_reports(false,null,null,21)) <> 2
    or exists (select from public.list_conversation_reports(false,null,null,21) r
      where r.details is not null or r.evidence is not null or r.subject_id is not null or r.rationale is not null) then
    raise exception 'Receipt count or private projection is incorrect';
  end if;
  begin
    perform public.submit_conversation_report(thread,'message',current_setting('fixture.own_report_message')::uuid,
      gen_random_uuid(),'other',null);
    raise exception 'Reporter submitted their own message' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.submit_conversation_report(thread,'account',null,report_key,'other','Changed');
    raise exception 'Conflicting request reuse succeeded' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','f7100000-0000-4000-8000-000000000004',true);
do $$
begin
  if public.has_conversation_report_review_access()
    or exists (select from public.list_conversation_reports(false,null,null,21)) then
    raise exception 'Unassigned listing staff can see conversation cases';
  end if;
  begin
    perform public.submit_conversation_report(current_setting('fixture.report_thread')::uuid,'account',null,gen_random_uuid(),'other',null);
    raise exception 'Outsider reporting was accepted' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.list_conversation_reports(true,'submitted',null,21);
    raise exception 'Unassigned staff saw the new queue' using errcode = 'XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','f7100000-0000-4000-8000-000000000001',true);
do $$
begin
  if exists (select from public.list_conversation_reports(true,'submitted',null,21)) then
    raise exception 'Assigned staff saw cases involving their own account';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','f7100000-0000-4000-8000-000000000003',true);
do $$
declare
  report_id uuid := current_setting('fixture.reported_conversation')::uuid;
begin
  if not exists (select from public.list_conversation_reports(true,'submitted',null,21) r where r.id = report_id
    and r.details = 'Synthetic details' and r.evidence = 'Synthetic counterpart evidence'
    and r.subject_id = 'f7100000-0000-4000-8000-000000000001') then
    raise exception 'Scoped reviewer did not receive the selected evidence';
  end if;
  perform public.decide_conversation_report(report_id,'escalated','Fixture staff outcome');
  perform public.decide_conversation_report(report_id,'escalated','Fixture staff outcome');
  begin
    perform public.decide_conversation_report(report_id,'dismissed','Conflicting replay');
    raise exception 'Reviewer mutated a recorded decision' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','f7100000-0000-4000-8000-000000000002',true);
do $$
begin
  if not exists (select from public.list_conversation_reports(false,'escalated',null,21) r where r.kind = 'message'
    and r.subject_id is null and r.evidence is null and r.rationale is null) then
    raise exception 'Reporter outcome is missing or exposes staff evidence';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.list_conversation_reports(boolean,text,uuid,integer)','execute')
    or has_function_privilege(current_user,'public.submit_conversation_report(uuid,text,uuid,uuid,text,text)','execute') then
    raise exception 'Anonymous reports permission exists';
  end if;
end;
$$;

rollback;
