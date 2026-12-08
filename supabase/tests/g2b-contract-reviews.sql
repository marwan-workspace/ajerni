-- Disposable synthetic fixtures. Apply all migrations first.
begin;

insert into auth.users(id) values
  ('81000000-0000-4000-8000-000000000001'),
  ('81000000-0000-4000-8000-000000000002'),
  ('81000000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, phone_number, role) values
  ('81000000-0000-4000-8000-000000000001','Review owner','review-fixture-1','lessor'),
  ('81000000-0000-4000-8000-000000000002','Review tenant','review-fixture-2','tenant'),
  ('81000000-0000-4000-8000-000000000003','Review outsider','review-fixture-3','tenant');
insert into public.properties (id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values ('82000000-0000-4000-8000-000000000001','81000000-0000-4000-8000-000000000001',
  'Review listing','Amman','Synthetic address','rent',350,'available');

set local role authenticated;
select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000002',true);
select set_config('fixture.review_offer',public.write_rental_offer(
  '83000000-0000-4000-8000-000000000001','create','82000000-0000-4000-8000-000000000001',
  p_monthly_rent => '345',p_starts_on => '2027-04-01'
)->>'id',true);

select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000001',true);
select public.write_rental_offer('83000000-0000-4000-8000-000000000002','accept',
  p_offer_id => current_setting('fixture.review_offer')::uuid,p_expected_revision => 1);
select set_config('fixture.review_contract',
  public.draft_contract_from_offer(current_setting('fixture.review_offer')::uuid)::text,true);
select set_config('fixture.review_version',
  (select id::text from public.contract_versions where contract_id=current_setting('fixture.review_contract')::uuid),true);

do $$
declare
  draft uuid := current_setting('fixture.review_contract')::uuid;
  version uuid := current_setting('fixture.review_version')::uuid;
  approval uuid;
begin
  approval := public.record_contract_version_review(draft,version,'approved',null);
  if approval is null or approval is distinct from public.record_contract_version_review(draft,version,'approved',null) then
    raise exception 'Identical approval retry was not deduplicated';
  end if;
  begin
    perform public.record_contract_version_review(draft,version,'changes_requested','Conflicting retry');
    raise exception 'Existing approval was changed' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  if exists (select version_id from public.contract_demo_review_copies) then
    raise exception 'One approval froze a demo review copy';
  end if;
  if has_column_privilege(current_user,'public.contract_demo_review_copies','snapshot_text','select')
     or has_table_privilege(current_user,'public.contract_demo_review_copies','insert,update') then
    raise exception 'Participants can directly read snapshot bytes or mutate the review copy';
  end if;
  if has_table_privilege(current_user,'public.contract_version_reviews','insert')
     or has_table_privilege(current_user,'public.contract_version_reviews','update') then
    raise exception 'Direct review write privilege exists';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000003',true);
do $$
begin
  if exists (select 1 from public.contract_version_reviews) then
    raise exception 'Outsider can read private review';
  end if;
  begin
    perform public.record_contract_version_review(current_setting('fixture.review_contract')::uuid,
      current_setting('fixture.review_version')::uuid,'approved',null);
    raise exception 'Outsider can approve contract' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000002',true);
select public.record_contract_version_review(current_setting('fixture.review_contract')::uuid,
  current_setting('fixture.review_version')::uuid,'approved','Reviewed fixture terms');
do $$
begin
  if (select count(id) from public.contract_version_reviews where decision='approved') <> 2
     or (select status from public.contracts where id=current_setting('fixture.review_contract')::uuid) <> 'draft' then
    raise exception 'Two approvals were not recorded or changed contract status';
  end if;
  if not exists (select version_id from public.contract_demo_review_copies
    where version_id = current_setting('fixture.review_version')::uuid and sha256 ~ '^[0-9a-f]{64}$') then
    raise exception 'The two approvals did not freeze a review copy';
  end if;
end;
$$;

do $$
declare
  draft uuid := current_setting('fixture.review_contract')::uuid;
  version uuid := current_setting('fixture.review_version')::uuid;
  request_id uuid := '85000000-0000-4000-8000-000000000001';
  proposed uuid;
begin
  begin
    perform public.propose_contract_version(draft,version,gen_random_uuid(),'347.251','2027-04-01',null);
    raise exception 'Unsupported JOD precision was accepted' using errcode = 'XX000';
  exception when check_violation then null;
  end;
  begin
    perform public.propose_contract_version(draft,version,gen_random_uuid(),'345.000','2027-04-01',null);
    raise exception 'Unchanged terms created a new version' using errcode = 'XX000';
  exception when check_violation then null;
  end;
  proposed := public.propose_contract_version(draft,version,request_id,'347.250','2027-04-02',null);
  if proposed is null or proposed is distinct from public.propose_contract_version(
    draft,version,request_id,'347.25','2027-04-02',null
  ) then raise exception 'Identical revision was duplicated'; end if;
  begin
    perform public.propose_contract_version(draft,version,request_id,'348','2027-04-02',null);
    raise exception 'Conflicting replay changed the proposed terms' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  if not exists (select 1 from public.contract_versions newer join public.contract_versions older
    on newer.previous_version_id = older.id
    where newer.id = proposed and older.id = version and newer.monthly_rent = 347.25
      and newer.source_offer_id = older.source_offer_id and newer.source_offer_revision = older.source_offer_revision
      and older.monthly_rent = 345) then
    raise exception 'Original terms or provenance changed';
  end if;
  perform set_config('fixture.second_version',proposed::text,true);
end;
$$;

select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000003',true);
do $$
begin
  if exists (select version_id from public.contract_demo_review_copies) then
    raise exception 'An outsider read review-copy metadata';
  end if;
  begin
    perform public.propose_contract_version(current_setting('fixture.review_contract')::uuid,
      current_setting('fixture.second_version')::uuid,gen_random_uuid(),'348','2027-04-02',null);
    raise exception 'Outsider proposed a version' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000001',true);
do $$
begin
  begin
    perform public.propose_contract_version(current_setting('fixture.review_contract')::uuid,
      current_setting('fixture.review_version')::uuid,gen_random_uuid(),'348','2027-04-02',null);
    raise exception 'Stale proposal overwrote the newer terms' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000002',true);
do $$
declare
  second uuid := current_setting('fixture.second_version')::uuid;
begin
  if exists (select version_id from public.contract_demo_review_copies where version_id=second)
     or exists (select 1 from public.contract_version_reviews where version_id=second) then
    raise exception 'Older approvals carried over to the new version';
  end if;
  perform public.record_contract_version_review(current_setting('fixture.review_contract')::uuid,
    second,'changes_requested','Review a newer fixture');
  if not exists (select 1 from public.contract_version_reviews where version_id=second
    and reviewer_id=auth.uid() and decision='changes_requested') then
    raise exception 'Requested changes were not recorded for the exact version';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.record_contract_version_review(uuid,uuid,text,text)','execute')
     or has_column_privilege(current_user,'public.contract_version_reviews','note','select') then
    raise exception 'Anonymous version review privilege exists';
  end if;
end;
$$;

reset role;
do $$
declare
  saved public.contract_demo_review_copies%rowtype;
  original uuid := current_setting('fixture.review_version')::uuid;
begin
  select * into strict saved from public.contract_demo_review_copies where version_id = original;
  if saved.sha256 <> encode(sha256(convert_to(saved.snapshot_text, 'UTF8')), 'hex')
     or saved.snapshot_text::jsonb->>'versionId' is distinct from original::text
     or saved.snapshot_text::jsonb->>'monthlyRentJod' is distinct from '345.000'
     or saved.snapshot_text::jsonb #>> '{agreementPreview,sections,3,ar,title}'
       is distinct from 'الفواتير وقراءات العدادات'
     or (select count(*) from public.contract_demo_review_copies) <> 1 then
    raise exception 'Stored review digest or exact version contents are incorrect';
  end if;
end;
$$;
rollback;
