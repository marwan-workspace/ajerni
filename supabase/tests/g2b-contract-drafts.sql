-- Disposable fixtures only. Apply the baseline and migrations first.
begin;

insert into auth.users(id) values
  ('71000000-0000-4000-8000-000000000001'),
  ('71000000-0000-4000-8000-000000000002'),
  ('71000000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, phone_number, role) values
  ('71000000-0000-4000-8000-000000000001','Contract owner','contract-fixture-1','lessor'),
  ('71000000-0000-4000-8000-000000000002','Contract tenant','contract-fixture-2','tenant'),
  ('71000000-0000-4000-8000-000000000003','Contract outsider','contract-fixture-3','tenant');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values
  ('72000000-0000-4000-8000-000000000001','71000000-0000-4000-8000-000000000001',
   'Contract listing','Amman','Synthetic address','rent',350,'available');

set local role authenticated;
select set_config('request.jwt.claim.sub','71000000-0000-4000-8000-000000000002',true);
do $$
declare
  bid jsonb;
begin
  bid := public.write_rental_offer('73000000-0000-4000-8000-000000000001','create',
    '72000000-0000-4000-8000-000000000001',p_monthly_rent => '340.250',
    p_starts_on => '2027-03-01');
  perform set_config('fixture.contract_offer',bid->>'id',true);
  begin
    perform public.draft_contract_from_offer((bid->>'id')::uuid);
    raise exception 'Open offer created an agreement' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','71000000-0000-4000-8000-000000000001',true);
select public.write_rental_offer('73000000-0000-4000-8000-000000000002','counter',
  p_offer_id => current_setting('fixture.contract_offer')::uuid,p_expected_revision => 1,
  p_monthly_rent => '347.500',p_starts_on => '2027-04-01',p_ends_on => '2027-07-01');

select set_config('request.jwt.claim.sub','71000000-0000-4000-8000-000000000002',true);
select public.write_rental_offer('73000000-0000-4000-8000-000000000003','accept',
  p_offer_id => current_setting('fixture.contract_offer')::uuid,p_expected_revision => 2);
do $$
declare
  bid uuid := current_setting('fixture.contract_offer')::uuid;
  draft_id uuid;
begin
  draft_id := public.draft_contract_from_offer(bid);
  if draft_id is null or draft_id is distinct from public.draft_contract_from_offer(bid)
     or (select count(id) from public.contracts where offer_id = bid) <> 1 then
    raise exception 'Draft creation was not idempotent';
  end if;
  if not exists (select 1 from public.contracts where id = draft_id and status = 'draft'
      and accepted_offer_revision = 2 and monthly_rent = 347.50 and tenant_id = auth.uid())
     or not exists (select 1 from public.contract_versions where contract_id = draft_id
      and version_no = 1 and source_offer_id = bid and source_offer_revision = 2
      and monthly_rent = 347.50 and start_date = '2027-04-01' and end_date = '2027-07-01') then
    raise exception 'The exact accepted revision was not copied';
  end if;
  if has_table_privilege(current_user,'public.contract_versions','update')
     or has_column_privilege(current_user,'public.contracts','contract_pdf_url','select') then
    raise exception 'Direct term editing or artifact access remains enabled';
  end if;
  if not exists (
    select 1 from public.contract_versions where contract_id = draft_id and version_no = 1
      and agreement_preview->>'templateId' = 'residential-rental-demo-v1'
      and jsonb_array_length(agreement_preview->'sections') = 7
      and agreement_preview #>> '{sections,3,ar,title}' = 'الفواتير وقراءات العدادات'
  ) then
    raise exception 'Expected a bilingual template snapshot';
  end if;
  perform set_config('fixture.contract_id',draft_id::text,true);
  perform set_config('fixture.agreement_preview', (
    select agreement_preview::text from public.contract_versions where contract_id = draft_id
  ), true);
end;
$$;

select set_config('request.jwt.claim.sub','71000000-0000-4000-8000-000000000001',true);
do $$
begin
  if public.draft_contract_from_offer(current_setting('fixture.contract_offer')::uuid)
    is distinct from current_setting('fixture.contract_id')::uuid then
    raise exception 'Owner retry did not reuse the original draft';
  end if;
  if (select agreement_preview from public.contract_versions
      where contract_id = current_setting('fixture.contract_id')::uuid)
    is distinct from current_setting('fixture.agreement_preview')::jsonb then
    raise exception 'Participants read different wording';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','71000000-0000-4000-8000-000000000003',true);
do $$
begin
  if exists (select 1 from public.contracts) or exists (select 1 from public.contract_versions) then
    raise exception 'An unrelated party can read draft terms';
  end if;
  begin
    perform public.draft_contract_from_offer(current_setting('fixture.contract_offer')::uuid);
    raise exception 'Unrelated party created an agreement' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege(current_user,'public.draft_contract_from_offer(uuid)','execute')
     or has_column_privilege(current_user,'public.contract_versions','monthly_rent','select') then
    raise exception 'Anonymous contract privilege exists';
  end if;
end;
$$;

reset role;
do $$
begin
  if not exists (
    select 1 from public.contracts where id = current_setting('fixture.contract_id')::uuid
      and total_agreed_price is null and lessor_signed_at is null and tenant_signed_at is null
  ) then
    raise exception 'The draft fabricated an agreement total or signature';
  end if;
end;
$$;
rollback;
