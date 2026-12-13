-- Disposable fixture. These Storage tables simulate metadata and RLS only.
begin;

-- Verify that a broad pre-existing policy cannot open the quarantined bucket.
create policy fixture_broad_object_access on storage.objects for all to public
  using (true) with check (true);
create policy fixture_broad_bucket_access on storage.buckets for all to public
  using (true) with check (true);
insert into storage.buckets(id, name) values ('ordinary-fixture', 'ordinary-fixture');
do $$
begin
  if not exists (
    select 1 from storage.buckets where id = 'inspection-evidence-quarantine'
      and not public and file_size_limit = 5242880
      and allowed_mime_types = array['image/jpeg','image/png']::text[]
  ) then raise exception 'Quarantine bucket configuration is incorrect'; end if;
end;
$$;

insert into auth.users(id) values
  ('b1100000-0000-4000-8000-000000000001'),
  ('b1100000-0000-4000-8000-000000000002'),
  ('b1100000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,phone_number,role) values
  ('b1100000-0000-4000-8000-000000000001','Evidence owner','evidence-fixture-1','lessor'),
  ('b1100000-0000-4000-8000-000000000002','Evidence tenant','evidence-fixture-2','tenant'),
  ('b1100000-0000-4000-8000-000000000003','Evidence outsider','evidence-fixture-3','tenant');
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
values ('b1200000-0000-4000-8000-000000000001','b1100000-0000-4000-8000-000000000001',
  'Evidence listing','Amman','Synthetic address','rent',350,'reserved');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,status)
values ('b1300000-0000-4000-8000-000000000001','b1200000-0000-4000-8000-000000000001',
  'b1100000-0000-4000-8000-000000000001','b1100000-0000-4000-8000-000000000002',
  'rent',350,current_date - 1,'active');

set local role authenticated;
select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000002',true);
select set_config('fixture.evidence_report',public.submit_handover_inspection(
  'b1300000-0000-4000-8000-000000000001','b1400000-0000-4000-8000-000000000001',
  'check_in','[{"room":"Hall","item":"Tile","condition":"wear"}]')::text,true);

do $$
declare
  report uuid := current_setting('fixture.evidence_report')::uuid;
  request_key uuid := 'b1500000-0000-4000-8000-000000000001';
  upload uuid;
  reservation jsonb;
begin
  upload := public.reserve_inspection_evidence(report,request_key,'image/jpeg');
  reservation := public.inspection_evidence_receipt(report,upload);
  if upload is null or upload is distinct from public.reserve_inspection_evidence(report,request_key,'image/jpeg')
     or reservation->>'status' <> 'reserved'
     or reservation->>'objectPath' <> (report::text || '/' || upload::text || '.jpg')
     or reservation is distinct from public.inspection_evidence_receipt(report,upload) then
    raise exception 'The reserved path or exact retry was not stable';
  end if;
  begin
    perform public.reserve_inspection_evidence(report,request_key,'image/png');
    raise exception 'Conflicting reservation retry was accepted' using errcode='XX000';
  exception when raise_exception then null;
  end;
  perform set_config('fixture.evidence_upload',upload::text,true);
  perform set_config('fixture.evidence_path',reservation->>'objectPath',true);
end;
$$;

select set_config('fixture.storage_operation','object.sign_upload_url',true);
do $$
begin
  begin
    insert into storage.objects(bucket_id,name)
      values ('inspection-evidence-quarantine',current_setting('fixture.evidence_path'));
    raise exception 'Signed upload operation bypassed direct upload scope' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

reset role;
update public.inspection_evidence_uploads set created_at=now()-interval '20 minutes', expires_at=now()-interval '5 minutes'
  where id=current_setting('fixture.evidence_upload')::uuid;
set local role authenticated;
select set_config('fixture.storage_operation','object.upload',true);
do $$
declare
  report uuid := current_setting('fixture.evidence_report')::uuid;
  upload uuid := current_setting('fixture.evidence_upload')::uuid;
  renewed uuid;
begin
  if public.inspection_evidence_receipt(report,upload)->>'status' <> 'expired' then
    raise exception 'Expired reservation still has a ready receipt';
  end if;
  begin
    insert into storage.objects(bucket_id,name)
      values ('inspection-evidence-quarantine',current_setting('fixture.evidence_path'));
    raise exception 'Expired reservation allowed an upload' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
  renewed := public.reserve_inspection_evidence(report,'b1500000-0000-4000-8000-000000000001','image/jpeg');
  if upload is distinct from renewed
     or public.inspection_evidence_receipt(report,upload)->>'status' <> 'reserved' then
    raise exception 'Retry did not reopen the same empty slot';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000001',true);
do $$
begin
  begin
    perform public.inspection_evidence_receipt(current_setting('fixture.evidence_report')::uuid,
      current_setting('fixture.evidence_upload')::uuid);
    raise exception 'Counterpart saw a private receipt' using errcode='XX000';
  exception when no_data_found then null;
  end;
  begin
    insert into storage.objects(bucket_id,name)
      values ('inspection-evidence-quarantine',current_setting('fixture.evidence_path'));
    raise exception 'Counterpart used the authors upload slot' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000002',true);
insert into storage.objects(bucket_id,name)
  values ('inspection-evidence-quarantine',current_setting('fixture.evidence_path'));
do $$
declare
  report uuid := current_setting('fixture.evidence_report')::uuid;
  upload uuid := current_setting('fixture.evidence_upload')::uuid;
begin
  if public.inspection_evidence_receipt(report,upload)->>'status' <> 'quarantined'
     or exists (select 1 from storage.objects where bucket_id='inspection-evidence-quarantine') then
    raise exception 'Metadata-only receipt or read quarantine boundary is incorrect';
  end if;
  update storage.objects set name = 'overwrite.jpg' where bucket_id = 'inspection-evidence-quarantine';
  if found then raise exception 'Author can overwrite evidence'; end if;
  delete from storage.objects where bucket_id = 'inspection-evidence-quarantine';
  if found then raise exception 'Author can delete evidence'; end if;
  update storage.buckets set public=true where id='inspection-evidence-quarantine';
  if found then raise exception 'Author can make quarantine public'; end if;
  for slot_no in 2..8 loop
    perform public.reserve_inspection_evidence(report,gen_random_uuid(),'image/png');
  end loop;
  begin
    perform public.reserve_inspection_evidence(report,gen_random_uuid(),'image/png');
    raise exception 'Exceeded per-report slot bound' using errcode='XX000';
  exception when raise_exception then null;
  end;
end;
$$;

set local role anon;
select set_config('request.jwt.claim.sub','',true);
do $$
begin
  if has_function_privilege(current_user,'public.inspection_evidence_receipt(uuid,uuid)','execute')
     or exists (select 1 from storage.objects where bucket_id='inspection-evidence-quarantine') then
    raise exception 'Anonymous evidence access exists';
  end if;
  begin
    insert into storage.objects(bucket_id,name) values ('inspection-evidence-quarantine','anonymous.jpg');
    raise exception 'Broad existing policy allowed anonymous quarantine insert' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
  insert into storage.objects(bucket_id,name) values ('ordinary-fixture','ordinary.jpg');
  if not exists (select 1 from storage.objects where bucket_id='ordinary-fixture') then
    raise exception 'Quarantine policy changed an unrelated bucket';
  end if;
end;
$$;
reset role;
set local role service_role;
do $$
declare
  report uuid := current_setting('fixture.evidence_report')::uuid;
  upload uuid := current_setting('fixture.evidence_upload')::uuid;
  actor uuid := 'b1100000-0000-4000-8000-000000000002';
  fixture_result text := encode(decode('524946460400000057454250','hex'),'base64');
begin
  if public.finish_inspection_photo(actor,report,upload,fixture_result) <> 'processed'
     or public.finish_inspection_photo(actor,report,upload,null) <> 'processed' then
    raise exception 'Finalize was not idempotent';
  end if;
  if not exists (select 1 from public.close_stale_inspection_photo_uploads()
    where object_path = current_setting('fixture.evidence_path')) then
    raise exception 'Processed original was not selected for cleanup';
  end if;
end;
$$;

reset role;
-- Model removal by the Storage API after the worker reads the cleanup batch.
delete from storage.objects where bucket_id = 'inspection-evidence-quarantine'
  and name = current_setting('fixture.evidence_path');
set local role authenticated;
select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000002',true);
select set_config('fixture.storage_operation','object.upload',true);
do $$
begin
  if has_function_privilege(current_user,'public.finish_inspection_photo(uuid,uuid,uuid,text)','execute') then
    raise exception 'Mobile roles can directly finalize a photo';
  end if;
  if public.inspection_evidence_receipt(current_setting('fixture.evidence_report')::uuid,
    current_setting('fixture.evidence_upload')::uuid)->>'status' <> 'processed' then
    raise exception 'Result did not survive removal of the original';
  end if;
  begin
    insert into storage.objects(bucket_id,name) values ('inspection-evidence-quarantine',current_setting('fixture.evidence_path'));
    raise exception 'Closed upload accepted a second original' using errcode='XX000';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000001',true);
do $$
declare
  report uuid := current_setting('fixture.evidence_report')::uuid;
  upload uuid := current_setting('fixture.evidence_upload')::uuid;
  result jsonb := public.list_inspection_photos(report);
begin
  if result->>'canUpload' <> 'false' or result->'items'->0->>'id' is distinct from upload::text
    or jsonb_array_length(result->'pending') <> 0 or public.read_inspection_photo(report,upload) is null then
    raise exception 'Counterpart could not view processed media or could see private upload data';
  end if;
end;
$$;
select set_config('request.jwt.claim.sub','b1100000-0000-4000-8000-000000000003',true);
do $$
declare
  report uuid := current_setting('fixture.evidence_report')::uuid;
  upload uuid := current_setting('fixture.evidence_upload')::uuid;
begin
  if public.read_inspection_photo(report,upload) is not null then raise exception 'Outsider read processed media'; end if;
  begin
    perform public.list_inspection_photos(report);
    raise exception 'Outsider saw photo list' using errcode='XX000';
  exception when no_data_found then null;
  end;
end;
$$;
rollback;
