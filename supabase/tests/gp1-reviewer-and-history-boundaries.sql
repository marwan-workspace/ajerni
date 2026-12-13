-- Synthetic, rollback-only acceptance evidence for issue #80.
begin;

do $$
declare
  owner_id uuid := gen_random_uuid();
  first_tenant uuid := gen_random_uuid();
  second_tenant uuid := gen_random_uuid();
  staff uuid := gen_random_uuid();
  replacement uuid := gen_random_uuid();
  listing uuid := gen_random_uuid();
  first_lease uuid := gen_random_uuid();
  second_lease uuid := gen_random_uuid();
begin
  perform set_config('fixture.owner',owner_id::text,true);
  perform set_config('fixture.old',first_tenant::text,true);
  perform set_config('fixture.new',second_tenant::text,true);
  perform set_config('fixture.staff',staff::text,true);
  perform set_config('fixture.replacement',replacement::text,true);
  perform set_config('fixture.listing',listing::text,true);
  perform set_config('fixture.lease',first_lease::text,true);
  perform set_config('fixture.successor',second_lease::text,true);
  insert into auth.users(id,email,email_confirmed_at)
    select id,id::text||'@example.test',now()
    from unnest(array[owner_id,first_tenant,second_tenant,staff,replacement]) as a(id);
  insert into public.profiles(id,full_name,role) values
    (owner_id,'Boundary owner','lessor'), (first_tenant,'First tenant','tenant'),
    (second_tenant,'Second tenant','tenant'), (staff,'Outgoing reviewer','admin'),
    (replacement,'Incoming reviewer','admin');
  insert into ajerni_internal.demo_identity_reviewers(profile_id) values (staff);
  insert into ajerni_internal.demo_ownership_reviewers(profile_id) values (staff);
  insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
    values(listing,owner_id,'Boundary property','Amman','Synthetic unit','rent',350,'reserved');
  insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,status)
    values(first_lease,listing,owner_id,first_tenant,'rent',350,current_date-20,'active');
end $$;

set local role service_role;
do $$
declare
  staff uuid := current_setting('fixture.staff')::uuid;
  identity_case jsonb := public.submit_demo_identity(current_setting('fixture.old')::uuid,'sample_match');
  ownership_case jsonb := public.submit_demo_ownership(current_setting('fixture.owner')::uuid,
    current_setting('fixture.listing')::uuid,'sample_match');
begin
  perform set_config('fixture.identity_case',identity_case->>'id',true);
  perform set_config('fixture.ownership_case',ownership_case->>'id',true);
  if (public.list_demo_identity_queue(staff)->'items') is distinct from jsonb_build_array(identity_case)
     or (public.list_demo_ownership_queue(staff)->'items') is distinct from jsonb_build_array(ownership_case)
  then raise exception 'Original reviewer did not receive both cases'; end if;
end $$;

-- The old reviewer stays an admin and retains the same actor ID. Moving the
-- assignment must invalidate both queue access and decisions on cached cases.
reset role;
update ajerni_internal.demo_identity_reviewers set profile_id=current_setting('fixture.replacement')::uuid
where profile_id=current_setting('fixture.staff')::uuid;
update ajerni_internal.demo_ownership_reviewers set profile_id=current_setting('fixture.replacement')::uuid
where profile_id=current_setting('fixture.staff')::uuid;

set local role service_role;
do $$
declare
  old_staff uuid := current_setting('fixture.staff')::uuid;
  new_staff uuid := current_setting('fixture.replacement')::uuid;
  identity_id uuid := current_setting('fixture.identity_case')::uuid;
  ownership_id uuid := current_setting('fixture.ownership_case')::uuid;
begin
  begin
    perform public.list_demo_identity_queue(old_staff);
    raise exception 'Former reviewer read identity queue';
  exception when insufficient_privilege then null; end;
  begin
    perform public.list_demo_ownership_queue(old_staff);
    raise exception 'Former reviewer read ownership queue';
  exception when insufficient_privilege then null; end;
  begin
    perform public.review_demo_identity(old_staff,identity_id,'demo_approved');
    raise exception 'Former reviewer decided cached identity case';
  exception when insufficient_privilege then null; end;
  begin
    perform public.review_demo_ownership(old_staff,ownership_id,'demo_approved');
    raise exception 'Former reviewer decided cached ownership case';
  exception when insufficient_privilege then null; end;
  if (public.list_demo_identity_queue(new_staff)#>>'{items,0,id}') is distinct from identity_id::text
    or (public.list_demo_ownership_queue(new_staff)#>>'{items,0,id}') is distinct from ownership_id::text
    then raise exception 'Incoming reviewer did not inherit the pending cases'; end if;
  perform public.review_demo_identity(new_staff,identity_id,'demo_approved');
  perform public.review_demo_ownership(new_staff,ownership_id,'demo_approved');
end $$;

reset role;
do $$ begin
  if not exists (select 1 from ajerni_internal.demo_identity_cases
    where id=current_setting('fixture.identity_case')::uuid and reviewer_id=current_setting('fixture.replacement')::uuid)
  or not exists (select 1 from ajerni_internal.demo_ownership_cases
    where id=current_setting('fixture.ownership_case')::uuid and reviewer_id=current_setting('fixture.replacement')::uuid)
  then raise exception 'Reviewer change not reflected in audit'; end if;
  if has_function_privilege('anon','public.read_tenancy_property_history(uuid)','execute')
    then raise exception 'Guest history access'; end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('fixture.owner'),true);
select set_config('fixture.check_in',public.submit_handover_inspection(
  current_setting('fixture.lease')::uuid,gen_random_uuid(),'check_in',
  '[{"room":"Hall","item":"Floor","condition":"wear"}]')::text,true);
select set_config('fixture.check_out',public.submit_handover_inspection(
  current_setting('fixture.lease')::uuid,gen_random_uuid(),'check_out',
  '[{"room":"Hall","item":"Floor","condition":"good"}]')::text,true);

select set_config('request.jwt.claim.sub',current_setting('fixture.old'),true);
do $$ begin
  if public.read_tenancy_property_history(current_setting('fixture.lease')::uuid)
     is distinct from '{"items":[]}'::jsonb then raise exception 'Unreviewed finding visible'; end if;
  perform public.respond_to_inspection(current_setting('fixture.check_in')::uuid,'disagreed','Private disagreement');
  perform public.respond_to_inspection(current_setting('fixture.check_out')::uuid,'acknowledged',null);
end $$;

-- Same property, same owner, different tenancy. Never leak the earlier stay.
reset role;
update public.contracts set status='completed',end_date=current_date-1 where id=current_setting('fixture.lease')::uuid;
insert into public.contracts(id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,status)
  values(current_setting('fixture.successor')::uuid,current_setting('fixture.listing')::uuid,
    current_setting('fixture.owner')::uuid,current_setting('fixture.new')::uuid,'rent',390,current_date,'active');
set local role authenticated;
do $$
declare actor text;
  lease uuid := current_setting('fixture.lease')::uuid;
  successor uuid := current_setting('fixture.successor')::uuid;
  history jsonb;
begin
  foreach actor in array array['old','owner'] loop
    perform set_config('request.jwt.claim.sub',current_setting('fixture.'||actor),true);
    history := public.read_tenancy_property_history(lease);
    if history#>>'{items,0,kind}' is distinct from 'check_out'
       or history#>>'{items,0,recordedAt}' is null
       or history is distinct from jsonb_build_object('items',jsonb_build_array(
          jsonb_build_object('kind','check_out','recordedAt',history#>>'{items,0,recordedAt}')))
    then raise exception 'History contained a disputed item, private field or unexpected record'; end if;
  end loop;
  foreach actor in array array['new','replacement','staff'] loop
    perform set_config('request.jwt.claim.sub',current_setting('fixture.'||actor),true);
    begin
      perform public.read_tenancy_property_history(lease);
      raise exception 'Later tenant or staff could read earlier stay';
    exception when no_data_found then null; end;
  end loop;
  perform set_config('request.jwt.claim.sub',current_setting('fixture.new'),true);
  if public.read_tenancy_property_history(successor) is distinct from '{"items":[]}'::jsonb
    then raise exception 'Previous event leaked to later stay'; end if;
  perform set_config('request.jwt.claim.sub',current_setting('fixture.old'),true);
  begin
    perform public.read_tenancy_property_history(successor);
    raise exception 'Earlier tenant accessed a later stay';
  exception when no_data_found then null; end;
end $$;
rollback;
