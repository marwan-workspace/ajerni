begin;

insert into auth.users(id,email,email_confirmed_at) values
  ('af990000-0000-4000-8000-000000000001','demo-applicant@example.test',now()),
  ('af990000-0000-4000-8000-000000000002','demo-reviewer@example.test',now()),
  ('af990000-0000-4000-8000-000000000003','demo-outsider@example.test',now()),
  ('af990000-0000-4000-8000-000000000004','nonsynthetic@example.org',now());
insert into public.profiles(id,full_name,role) values
  ('af990000-0000-4000-8000-000000000001','Demo applicant','tenant'),
  ('af990000-0000-4000-8000-000000000002','Demo reviewer','admin'),
  ('af990000-0000-4000-8000-000000000003','Unassigned demo staff','admin'),
  ('af990000-0000-4000-8000-000000000004','Unsupported account','tenant');
insert into ajerni_internal.demo_identity_reviewers(profile_id) values
  ('af990000-0000-4000-8000-000000000002');

set local role authenticated;
do $$ begin
  if has_function_privilege(current_user,'public.read_demo_identity(uuid)','execute')
    then raise exception 'Client can supply their own actor or review route'; end if;
end $$;

set local role service_role;
do $$
declare
  applicant constant uuid := 'af990000-0000-4000-8000-000000000001';
  reviewer constant uuid := 'af990000-0000-4000-8000-000000000002';
  unassigned constant uuid := 'af990000-0000-4000-8000-000000000003';
  id uuid;
  first jsonb;
begin
  first := public.submit_demo_identity(applicant,'sample_match');
  id := (first->>'id')::uuid;
  if public.submit_demo_identity(applicant,'sample_match') <> first then
    raise exception 'Submission retry changed the case';
  end if;
  if (public.read_demo_identity(unassigned)->>'request') is not null then
    raise exception 'Outsider saw a case';
  end if;
  begin
    perform public.list_demo_identity_queue(unassigned);
    raise exception 'Unassigned staff could read the queue';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.read_demo_identity('af990000-0000-4000-8000-000000000004');
    raise exception 'Nonsynthetic account could use the demo';
  exception when no_data_found then null;
  end;
  if jsonb_array_length(public.list_demo_identity_queue(reviewer)->'items') <> 1 then
    raise exception 'Assigned reviewer could not see one synthetic case';
  end if;
  perform public.review_demo_identity(reviewer,id,'demo_approved');
  perform public.review_demo_identity(reviewer,id,'demo_approved');
  if public.read_demo_identity(applicant)#>>'{request,status}' <> 'demo_approved' then
    raise exception 'Applicant did not see the outcome';
  end if;
end;
$$;

reset role;
do $$ begin
  if exists(select 1 from public.profiles where id='af990000-0000-4000-8000-000000000001' and is_verified)
    or not exists(select 1 from ajerni_internal.demo_identity_cases
      where actor_id='af990000-0000-4000-8000-000000000001' and reviewer_id='af990000-0000-4000-8000-000000000002'
        and reviewed_at is not null)
  then raise exception 'Demo altered profile or missed audit record'; end if;
end $$;
rollback;
