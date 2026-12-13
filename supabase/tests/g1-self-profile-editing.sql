begin;

insert into auth.users (id, email, email_confirmed_at) values
  ('be360000-0000-4000-8000-000000000001', 'rename-owner@example.test', now()),
  ('be360000-0000-4000-8000-000000000002', 'rename-neighbor@example.test', now()),
  ('be360000-0000-4000-8000-000000000003', 'rename-missing@example.test', now());
insert into public.profiles (id, full_name, role, is_verified) values
  ('be360000-0000-4000-8000-000000000001', 'Original', 'lessor', true),
  ('be360000-0000-4000-8000-000000000002', 'Neighbor', 'tenant', false);

do $$
begin
  if has_function_privilege('anon', 'public.rename_my_profile(text)', 'execute')
     or has_column_privilege('authenticated', 'public.profiles', 'full_name', 'update') then
    raise exception 'A direct profile write is available';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','be360000-0000-4000-8000-000000000001',true);
do $$
declare
  edited jsonb := public.rename_my_profile('  اسم جديد  ');
begin
  if edited->>'full_name' is distinct from 'اسم جديد'
     or edited->>'role' is distinct from 'lessor'
     or edited->'is_verified' is distinct from 'true'::jsonb
     or edited ? 'national_id' or edited ? 'phone_number' then
    raise exception 'Unexpected edit result';
  end if;
  if public.rename_my_profile('اسم جديد') is distinct from edited then
    raise exception 'Same-name retry did not return the same profile';
  end if;
  begin
    perform public.rename_my_profile('a' || chr(10) || 'b');
    raise exception 'Invalid name was saved';
  exception when check_violation then null;
  end;
end;
$$;

select set_config('request.jwt.claim.sub','be360000-0000-4000-8000-000000000002',true);
do $$
begin
  if (select full_name from public.profiles where id = auth.uid()) is distinct from 'Neighbor'
     or exists (select 1 from public.profiles where id <> auth.uid()) then
    raise exception 'An unrelated account was affected';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub','be360000-0000-4000-8000-000000000003',true);
do $$
begin
  begin
    perform public.rename_my_profile('Missing');
    raise exception 'A rename silently created a profile';
  exception when no_data_found then null;
  end;
end;
$$;

rollback;
