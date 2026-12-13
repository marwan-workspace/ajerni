-- Synthetic inspection records and participants.
begin;

insert into auth.users(id) values
  ('d0100000-0000-4000-8000-000000000001'),('d0100000-0000-4000-8000-000000000002'),
  ('d0100000-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,phone_number,role) values
  ('d0100000-0000-4000-8000-000000000001','Fixture owner','inspection-review-1','lessor'),
  ('d0100000-0000-4000-8000-000000000002','Fixture renter','inspection-review-2','tenant'),
  ('d0100000-0000-4000-8000-000000000003','Fixture outsider','inspection-review-3','tenant');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly,status)
values ('d0200000-0000-4000-8000-000000000001','d0100000-0000-4000-8000-000000000001',
  'Inspection review property','Amman','Synthetic address','rent',300,'reserved');
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,status)
values ('d0300000-0000-4000-8000-000000000001','d0200000-0000-4000-8000-000000000001',
  'd0100000-0000-4000-8000-000000000001','d0100000-0000-4000-8000-000000000002','rent',300,current_date-2,'active');

set local role authenticated;
select set_config('request.jwt.claim.sub','d0100000-0000-4000-8000-000000000001',true);
select set_config('fixture.inspection_review_id',public.submit_handover_inspection(
  'd0300000-0000-4000-8000-000000000001',gen_random_uuid(),'check_in',
  '[{"room":"Hall","item":"Floor","condition":"wear"}]'
)::text,true);
select set_config('fixture.checkout_review_id',public.submit_handover_inspection(
  'd0300000-0000-4000-8000-000000000001',gen_random_uuid(),'check_out',
  '[{"room":"Hall","item":"Floor","condition":"good"}]'
)::text,true);
do $$
declare report_id uuid := current_setting('fixture.inspection_review_id')::uuid;
begin
  if public.read_inspection_review(report_id)->>'mayRespond' <> 'false' then
    raise exception 'Report author can respond to their own findings';
  end if;
  begin
    perform public.respond_to_inspection(report_id,'acknowledged',null);
    raise exception 'Author submitted a response' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','d0100000-0000-4000-8000-000000000003',true);
do $$
declare report_id uuid := current_setting('fixture.inspection_review_id')::uuid;
begin
  begin
    perform public.read_inspection_review(report_id);
    raise exception 'Outsider read the response' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
  begin
    perform public.respond_to_inspection(report_id,'acknowledged',null);
    raise exception 'Outsider submitted a response' using errcode = 'XX000';
  exception when no_data_found then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','d0100000-0000-4000-8000-000000000002',true);
do $$
declare
  report_id uuid := current_setting('fixture.inspection_review_id')::uuid;
  first_response jsonb;
begin
  if public.read_inspection_review(report_id) <> '{"mayRespond":true,"response":null}'::jsonb then
    raise exception 'Other participant should be able to respond';
  end if;
  begin
    perform public.respond_to_inspection(report_id,'disagreed',E' \n ');
    raise exception 'Blank disagreement accepted' using errcode = 'XX000';
  exception when check_violation then null;
  end;
  perform public.respond_to_inspection(report_id,'disagreed','  Synthetic disagreement  ');
  first_response := public.read_inspection_review(report_id);
  perform public.respond_to_inspection(report_id,'disagreed','Synthetic disagreement');
  if public.read_inspection_review(report_id) is distinct from first_response
    or first_response->>'mayRespond' <> 'false'
    or first_response->'response'->>'note' <> 'Synthetic disagreement' then
    raise exception 'Exact response was duplicated or did not round-trip';
  end if;
  begin
    perform public.respond_to_inspection(report_id,'acknowledged',null);
    raise exception 'Conflicting response overwrote existing response' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
end;
$$;

reset role;
update public.contracts set status = 'completed' where id = 'd0300000-0000-4000-8000-000000000001';
set local role authenticated;
do $$
declare report_id uuid := current_setting('fixture.checkout_review_id')::uuid;
begin
  perform public.respond_to_inspection(report_id,'acknowledged',null);
  if public.read_inspection_review(report_id)->'response'->>'decision' <> 'acknowledged' then
    raise exception 'Completed inspection cannot be acknowledged';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','d0100000-0000-4000-8000-000000000001',true);
do $$
begin
  if public.read_inspection_review(current_setting('fixture.inspection_review_id')::uuid)->'response'->>'decision' <> 'disagreed' then
    raise exception 'Author cannot see the recorded response';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if has_function_privilege('anon','public.read_inspection_review(uuid)','execute')
    or has_function_privilege('anon','public.respond_to_inspection(uuid,text,text)','execute') then
    raise exception 'Guest review access exists';
  end if;
end;
$$;

rollback;
