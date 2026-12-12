begin;

insert into auth.users(id, email, email_confirmed_at) values
  ('af980000-0000-4000-8000-000000000001','owner@example.test',now()),
  ('af980000-0000-4000-8000-000000000002','staff@example.test',now()),
  ('af980000-0000-4000-8000-000000000003','unassigned@example.test',now());
insert into public.profiles(id, full_name, role) values
  ('af980000-0000-4000-8000-000000000001','Synthetic owner','lessor'),
  ('af980000-0000-4000-8000-000000000002','Synthetic reviewer','admin'),
  ('af980000-0000-4000-8000-000000000003','Unassigned demo staff','admin');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values
  ('af980000-0000-4000-8000-000000000011','af980000-0000-4000-8000-000000000001',
    'Synthetic listing','Amman','Private fixture address','rent',350,'draft');
insert into ajerni_internal.demo_identity_reviewers(profile_id)
values ('af980000-0000-4000-8000-000000000003');
insert into ajerni_internal.demo_ownership_reviewers(profile_id)
values ('af980000-0000-4000-8000-000000000002');

set local role authenticated;
do $$ begin
  if has_function_privilege(current_user, 'public.read_demo_ownership(uuid,uuid)', 'execute')
    or has_function_privilege(current_user, 'public.review_demo_ownership(uuid,uuid,text)', 'execute')
    then raise exception 'Clients can supply actors or access private review directly'; end if;
end $$;

set local role service_role;
do $$
declare
  owner_id constant uuid := 'af980000-0000-4000-8000-000000000001';
  reviewer constant uuid := 'af980000-0000-4000-8000-000000000002';
  unrelated constant uuid := 'af980000-0000-4000-8000-000000000003';
  listing constant uuid := 'af980000-0000-4000-8000-000000000011';
  submitted jsonb;
  approved jsonb;
  case_id uuid;
begin
  begin
    perform public.submit_demo_ownership(unrelated, listing, 'sample_match');
    raise exception 'Unrelated user could submit a case';
  exception when no_data_found then null; end;

  submitted := public.submit_demo_ownership(owner_id, listing, 'sample_match');
  case_id := (submitted->>'id')::uuid;
  if public.submit_demo_ownership(owner_id, listing, 'sample_match') <> submitted
    then raise exception 'Retry created a different case'; end if;

  begin
    perform public.read_demo_ownership(unrelated, listing);
    raise exception 'Unrelated user could read a case';
  exception when no_data_found then null; end;
  begin
    perform public.list_demo_ownership_queue(unrelated);
    raise exception 'Identity reviewer could see ownership cases';
  exception when insufficient_privilege then null; end;

  if public.list_demo_ownership_queue(reviewer)->'items' <> jsonb_build_array(submitted)
    then raise exception 'Assigned reviewer received an unexpected queue'; end if;
  approved := public.review_demo_ownership(reviewer, case_id, 'demo_approved');
  if approved->>'status' <> 'demo_approved'
    or public.review_demo_ownership(reviewer, case_id, 'demo_approved') <> approved
    or public.read_demo_ownership(owner_id, listing)->'request' <> approved
    then raise exception 'Review or retry produced the wrong receipt'; end if;
  begin
    perform public.review_demo_ownership(reviewer, case_id, 'demo_declined');
    raise exception 'A completed decision changed' using errcode = 'XX000';
  exception when raise_exception then null; end;
end $$;

reset role;
do $$ begin
  if (select status from public.properties where id = 'af980000-0000-4000-8000-000000000011') <> 'draft'
    or (select is_verified from public.profiles where id = 'af980000-0000-4000-8000-000000000001')
    then raise exception 'Demo decision changed real listing or verification status'; end if;

  if not exists (
    select 1 from ajerni_internal.demo_ownership_cases
    where listing_id = 'af980000-0000-4000-8000-000000000011'
      and reviewer_id = 'af980000-0000-4000-8000-000000000002' and reviewed_at is not null
  ) then raise exception 'Review failed to record an audit event'; end if;
end $$;

rollback;
