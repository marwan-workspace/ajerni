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

reset role;
do $$
declare
  draft uuid := current_setting('fixture.review_contract')::uuid;
  version uuid := current_setting('fixture.review_version')::uuid;
  lessor uuid := '81000000-0000-4000-8000-000000000001';
  tenant uuid := '81000000-0000-4000-8000-000000000002';
  outsider uuid := '81000000-0000-4000-8000-000000000003';
  lessor_challenge uuid := gen_random_uuid();
  tenant_challenge uuid := gen_random_uuid();
  sha text := (select sha256 from public.contract_demo_review_copies where version_id = version);
  good text := repeat('a', 64);
  bad text := repeat('b', 64);
  doc uuid;
  pdf bytea := convert_to('%PDF-1.7 synthetic acceptance fixture', 'UTF8');
  pdf_sha text;
begin
  if has_function_privilege('authenticated','public.issue_demo_signing_challenge(uuid,uuid,uuid,text,uuid,text)','execute')
     or has_function_privilege('authenticated','public.confirm_demo_signing_challenge(uuid,uuid,uuid,text,uuid,text,boolean)','execute')
     or not has_function_privilege('service_role','public.issue_demo_signing_challenge(uuid,uuid,uuid,text,uuid,text)','execute')
     or has_table_privilege('service_role','ajerni_internal.demo_signature_events','insert,update') then
    raise exception 'Demo signing grants bypass the guarded API';
  end if;
  begin
    perform public.issue_demo_signing_challenge(draft, version, outsider, sha, gen_random_uuid(), good);
    raise exception 'An outsider reserved a challenge';
  exception when no_data_found then null;
  end;
  begin
    perform public.issue_demo_signing_challenge(draft, version, lessor, bad, gen_random_uuid(), good);
    raise exception 'A challenge used a different agreement digest' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  perform public.issue_demo_signing_challenge(draft, version, lessor, sha, lessor_challenge, good);
  begin
    perform public.issue_demo_signing_challenge(draft, version, lessor, sha, gen_random_uuid(), good);
    raise exception 'Resending skipped the cooldown';
  exception when sqlstate 'PT429' then null;
  end;
  if public.confirm_demo_signing_challenge(draft, version, tenant, sha, lessor_challenge, good, true) then
    raise exception 'A code crossed participant boundaries';
  end if;
  begin
    perform public.confirm_demo_signing_challenge(draft, version, lessor, sha, lessor_challenge, good, false);
    raise exception 'Consent was bypassed';
  exception when check_violation then null;
  end;

  for n in 1..5 loop
    if public.confirm_demo_signing_challenge(draft, version, lessor, sha, lessor_challenge, bad, true) then
      raise exception 'An incorrect code was accepted';
    end if;
  end loop;
  if public.confirm_demo_signing_challenge(draft, version, lessor, sha, lessor_challenge, good, true) then
    raise exception 'A locked code was accepted';
  end if;
  update ajerni_internal.demo_signing_challenges set issued_at = now() - interval '6 minutes', attempts = 0
    where id = lessor_challenge;
  if public.confirm_demo_signing_challenge(draft, version, lessor, sha, lessor_challenge, good, true) then
    raise exception 'An expired code was accepted';
  end if;

  perform public.issue_demo_signing_challenge(draft, version, lessor, sha, gen_random_uuid(), good);
  if public.confirm_demo_signing_challenge(draft, version, lessor, sha, lessor_challenge, good, true) then
    raise exception 'A replaced signing code was accepted';
  end if;
  select id into strict lessor_challenge from ajerni_internal.demo_signing_challenges
    where contract_id = draft and actor_id = lessor;
  perform public.issue_demo_signing_challenge(draft, version, tenant, sha, tenant_challenge, bad);
  if not public.confirm_demo_signing_challenge(draft, version, lessor, sha, lessor_challenge, good, true) then
    raise exception 'The lessor code did not confirm';
  end if;
  begin
    perform public.reserve_demo_agreement_document(draft, version, lessor, sha);
    raise exception 'A single signature permitted PDF issuance' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  if not public.confirm_demo_signing_challenge(draft, version, tenant, sha, tenant_challenge, bad, true) then
    raise exception 'The tenant code did not confirm';
  end if;
  if not public.confirm_demo_signing_challenge(draft, version, tenant, sha, tenant_challenge, bad, true) then
    raise exception 'An exact retry did not return the signature';
  end if;
  if (select count(*) from ajerni_internal.demo_signature_events where version_id = version) <> 2 then
    raise exception 'Demo signatures did not record exactly once for both parties';
  end if;
  if public.read_demo_signing_status(draft, version, lessor)->>'otherSignedAt' is null
     or (select status from public.contracts where id = draft) <> 'draft' then
    raise exception 'The demo signature status or live contract status is incorrect';
  end if;

  if has_table_privilege('authenticated','ajerni_internal.demo_agreement_documents','select')
     or has_function_privilege('authenticated','public.read_demo_agreement_document(uuid,uuid,uuid)','execute')
     or has_function_privilege('anon','public.verify_demo_agreement_document(uuid)','execute') then
    raise exception 'Direct access bypasses the demo document service';
  end if;
  doc := (public.reserve_demo_agreement_document(draft, version, lessor, sha)->>'id')::uuid;
  if doc is null or (public.reserve_demo_agreement_document(draft, version, tenant, sha)->>'id')::uuid is distinct from doc
     or public.verify_demo_agreement_document(doc) is not null then
    raise exception 'Document reservation is public or returned different references';
  end if;
  begin
    perform public.read_demo_agreement_document(draft, version, tenant);
    raise exception 'An unissued document was delivered';
  exception when no_data_found then null;
  end;
  pdf_sha := public.issue_demo_agreement_document(draft, version, tenant, sha, doc, encode(pdf,'base64'));
  if pdf_sha is distinct from encode(sha256(pdf),'hex')
     or public.verify_demo_agreement_document(doc) is distinct from pdf_sha
     or decode(public.read_demo_agreement_document(draft, version, lessor),'base64') is distinct from pdf then
    raise exception 'PDF bytes and public digest do not match';
  end if;
  if public.issue_demo_agreement_document(draft, version, lessor, sha, doc,
      encode(convert_to('%PDF-1.7 changed retry','UTF8'),'base64')) is distinct from pdf_sha
    or decode(public.read_demo_agreement_document(draft, version, tenant),'base64') is distinct from pdf then
    raise exception 'A repeated issue request replaced the previously stored PDF';
  end if;
  begin
    perform public.read_demo_agreement_document(draft, version, outsider);
    raise exception 'An outsider read the PDF';
  exception when no_data_found then null;
  end;
end;
$$;
set local role authenticated;
select set_config('request.jwt.claim.sub','81000000-0000-4000-8000-000000000002',true);

do $$
declare
  draft uuid := current_setting('fixture.review_contract')::uuid;
  version uuid := current_setting('fixture.review_version')::uuid;
  request_id uuid := '85000000-0000-4000-8000-000000000001';
  proposed uuid;
begin
  begin
    perform public.propose_contract_version(draft,version,gen_random_uuid(),'347.2511','2027-04-01',null);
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
  begin
    perform public.confirm_demo_signing_challenge(current_setting('fixture.review_contract')::uuid, original,
      '81000000-0000-4000-8000-000000000001', saved.sha256,
      gen_random_uuid(), repeat('a',64), true);
    raise exception 'A previous version could still be signed' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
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
