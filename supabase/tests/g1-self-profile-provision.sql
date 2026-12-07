begin;

insert into auth.users (id, email, email_confirmed_at, phone, phone_confirmed_at) values
  ('be110000-0000-4000-8000-000000000001', 'verified@example.test', now(), null, null),
  ('be110000-0000-4000-8000-000000000002', 'pending@example.test', null, null, null),
  ('be110000-0000-4000-8000-000000000003', null, null, '00000000', now()),
  ('be110000-0000-4000-8000-000000000004', 'owner@example.test', now(), null, null);
insert into public.profiles (id, full_name, role, is_verified) values
  ('be110000-0000-4000-8000-000000000004', 'Existing owner', 'lessor', true);

set local role anon;
do $$
begin
  if has_function_privilege(current_user, 'public.provision_my_profile(text)', 'execute') then
    raise exception 'Anonymous role has provisioning access';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','be110000-0000-4000-8000-000000000002',true);
do $$
begin
  begin
    perform public.provision_my_profile('Pending email');
    raise exception 'Unconfirmed email was accepted';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','be110000-0000-4000-8000-000000000001',true);
select public.provision_my_profile('  مستخدم تجريبي  ');
select public.provision_my_profile('مستخدم تجريبي');
do $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid()
    and full_name = 'مستخدم تجريبي' and role = 'tenant' and not is_verified) then
    raise exception 'Provisioning did not produce a basic self profile';
  end if;
  if exists (select 1 from public.profiles where id <> auth.uid()) then
    raise exception 'Provisioning affected profile row isolation';
  end if;
  begin
    perform public.provision_my_profile('Different name');
    raise exception 'A second provisioning changed the profile' using errcode = 'XX000';
  exception when raise_exception then null;
  end;
  begin
    perform public.provision_my_profile(E'Name\nControl');
    raise exception 'A control character was accepted';
  exception when check_violation then null;
  end;
  begin
    update public.profiles set role = 'admin', is_verified = true where id = auth.uid();
    raise exception 'Provisioned account could promote itself';
  exception when insufficient_privilege then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','be110000-0000-4000-8000-000000000003',true);
select public.provision_my_profile('Phone account');
select set_config('request.jwt.claim.sub','be110000-0000-4000-8000-000000000004',true);
select public.provision_my_profile('Existing owner');

reset role;
do $$
begin
  if exists (select 1 from public.profiles where id = 'be110000-0000-4000-8000-000000000002') then
    raise exception 'An unconfirmed session created a row';
  end if;
  if not exists (select 1 from public.profiles where id = 'be110000-0000-4000-8000-000000000003' and phone_number is null) then
    raise exception 'Verified phone could not provision without copying private contact information';
  end if;
  if not exists (select 1 from public.profiles where id = 'be110000-0000-4000-8000-000000000004' and role = 'lessor' and is_verified) then
    raise exception 'Provisioning reset an existing profile';
  end if;
end;
$$;

rollback;
