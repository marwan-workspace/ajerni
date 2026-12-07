-- Disposable synthetic fixtures. Apply all migrations first.
begin;

insert into auth.users(id) values
  ('a1100000-0000-4000-8000-000000000001'),
  ('a1100000-0000-4000-8000-000000000002'),
  ('a1100000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,phone_number,role) values
  ('a1100000-0000-4000-8000-000000000001','Inspection owner','inspect-fixture-1','lessor'),
  ('a1100000-0000-4000-8000-000000000002','Inspection tenant','inspect-fixture-2','tenant'),
  ('a1100000-0000-4000-8000-000000000003','Inspection outsider','inspect-fixture-3','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('a1200000-0000-4000-8000-000000000001','a1100000-0000-4000-8000-000000000001',
  'Inspection listing','Amman','Synthetic address','rent',350,'reserved');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,status) values
  ('a1300000-0000-4000-8000-000000000001','a1200000-0000-4000-8000-000000000001',
   'a1100000-0000-4000-8000-000000000001','a1100000-0000-4000-8000-000000000002','rent',350,'2027-01-01','active'),
  ('a1300000-0000-4000-8000-000000000002','a1200000-0000-4000-8000-000000000001',
   'a1100000-0000-4000-8000-000000000001','a1100000-0000-4000-8000-000000000002','rent',350,'2027-01-01','draft');
insert into public.inspections(contract_id,inspector_id,type,photos) values
  ('a1300000-0000-4000-8000-000000000001','a1100000-0000-4000-8000-000000000001','check_in','["legacy-fixture"]');

set local role authenticated;
select set_config('request.jwt.claim.sub','a1100000-0000-4000-8000-000000000002',true);
do $$
declare
  agreement uuid := 'a1300000-0000-4000-8000-000000000001';
  request_key uuid := 'a1400000-0000-4000-8000-000000000001';
  findings jsonb := '[{"room":"Kitchen","item":"Counter","condition":"wear"},{"room":"Hall","item":"Tile","condition":"good"}]';
  report uuid;
begin
  if exists (select 1 from public.inspections) then
    raise exception 'Unreconciled legacy inspection is still exposed';
  end if;
  report := public.submit_handover_inspection(agreement,request_key,'check_in',findings,'Synthetic notes');
  if report is null or report is distinct from public.submit_handover_inspection(
      agreement,request_key,'check_in',findings,'Synthetic notes')
     or (select count(id) from public.inspections where contract_id=agreement) <> 1
     or not exists (select 1 from public.inspections where id=report and inspector_id=auth.uid()) then
    raise exception 'Submission did not derive the caller or deduplicate';
  end if;
  if (select array_agg(room order by position) from public.inspection_findings where inspection_id=report)
     is distinct from array['Kitchen','Hall']::text[] then
    raise exception 'Finding order or snapshot was lost';
  end if;
  begin
    perform public.submit_handover_inspection(agreement,request_key,'routine',findings,'Synthetic notes');
    raise exception 'Changed report reused idempotency key' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.submit_handover_inspection('a1300000-0000-4000-8000-000000000002',
      'a1400000-0000-4000-8000-000000000002','check_in',findings);
    raise exception 'Draft contract accepted inspection' using errcode='XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.submit_handover_inspection(agreement,'a1400000-0000-4000-8000-000000000003',
      'check_in','[{"room":"Kitchen","item":"Counter","condition":"wear","photoUrl":"fixture"}]');
    raise exception 'Unreviewed attachment accepted by direct RPC' using errcode='XX000';
  exception when check_violation then null;
  end;
  if has_column_privilege(current_user,'public.inspections','photos','select')
     or has_column_privilege(current_user,'public.inspections','request_id','select')
     or has_table_privilege(current_user,'public.inspection_findings','insert')
     or has_table_privilege(current_user,'public.inspection_findings','update') then
    raise exception 'Unsafe attachment or write grants on inspection records';
  end if;
  perform set_config('fixture.inspection_id',report::text,true);
end;
$$;

select set_config('request.jwt.claim.sub','a1100000-0000-4000-8000-000000000001',true);
do $$
begin
  if (select count(position) from public.inspection_findings
    where inspection_id=current_setting('fixture.inspection_id')::uuid) <> 2 then
    raise exception 'Counterpart cannot read the submitted findings';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','a1100000-0000-4000-8000-000000000003',true);
do $$
begin
  if exists (select 1 from public.inspections) or exists (select 1 from public.inspection_findings) then
    raise exception 'Outsider saw inspection data';
  end if;
  begin
    perform public.submit_handover_inspection('a1300000-0000-4000-8000-000000000001',
      'a1400000-0000-4000-8000-000000000001','check_in','[{"room":"Hall","item":"Tile","condition":"good"}]');
    raise exception 'Outsider submitted a report' using errcode='XX000';
  exception when no_data_found then null;
  end;
end;
$$;

reset role;
update public.contracts set status='completed' where id='a1300000-0000-4000-8000-000000000001';
set local role authenticated;
select set_config('request.jwt.claim.sub','a1100000-0000-4000-8000-000000000002',true);
do $$
declare
  agreement uuid := 'a1300000-0000-4000-8000-000000000001';
  findings jsonb := '[{"room":"Kitchen","item":"Counter","condition":"wear"},{"room":"Hall","item":"Tile","condition":"good"}]';
begin
  if current_setting('fixture.inspection_id')::uuid is distinct from public.submit_handover_inspection(
      agreement,'a1400000-0000-4000-8000-000000000001','check_in',findings,'Synthetic notes') then
    raise exception 'Completion lost an existing replay';
  end if;
  begin
    perform public.submit_handover_inspection(agreement,'a1400000-0000-4000-8000-000000000004','check_out',findings);
    raise exception 'Completed contract accepted a new report' using errcode='XX000';
  exception when raise_exception then null;
  end;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.submit_handover_inspection(uuid,uuid,text,jsonb,text)','execute')
     or has_column_privilege(current_user,'public.inspection_findings','note','select') then
    raise exception 'Anonymous inspection privilege exists';
  end if;
end;
$$;
rollback;
