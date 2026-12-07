-- Run after fixture-auth.sql, schema.sql and all G1 migrations in a disposable DB.
begin;

insert into auth.users (id) values
  ('10000000-0000-4000-8000-000000000001'),
  ('10000000-0000-4000-8000-000000000002'),
  ('10000000-0000-4000-8000-000000000003');
insert into public.profiles (id, full_name, phone_number, national_id, role, is_verified)
values
  ('10000000-0000-4000-8000-000000000001', 'Fixture owner', 'fixture-1', 'fixture-id-1', 'lessor', true),
  ('10000000-0000-4000-8000-000000000002', 'Fixture second owner', 'fixture-2', null, 'lessor', true),
  ('10000000-0000-4000-8000-000000000003', 'Fixture tenant', 'fixture-3', null, 'tenant', false);

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', true);
do $$
declare
  draft uuid;
begin
  if (select count(id) from public.profiles) <> 1 then
    raise exception 'Authenticated profile read is not self-only';
  end if;
  if has_column_privilege(current_user, 'public.profiles', 'national_id', 'select')
     or has_column_privilege(current_user, 'public.profiles', 'phone_number', 'select') then
    raise exception 'Profile PII can be read by a routine account';
  end if;
  insert into public.properties (owner_id, title, city, address_line, listing_purpose, rental_price_monthly)
  values (auth.uid(), 'G1 fixture', 'Amman', 'Private fixture address', 'rent', 350.25)
  returning id into draft;
  if not exists (select 1 from public.properties where id = draft and status = 'draft') then
    raise exception 'Owner cannot read the newly created draft';
  end if;
  update public.properties set title = 'G1 updated fixture' where id = draft;
  if not found then raise exception 'Owner cannot edit own draft'; end if;
  perform set_config('fixture.draft_id', draft::text, true);
end;
$$;

select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000002', true);
do $$
declare
  draft uuid := current_setting('fixture.draft_id')::uuid;
begin
  if exists (select 1 from public.properties where id = draft) then
    raise exception 'Another lessor read a private draft';
  end if;
  update public.properties set title = 'Forbidden fixture update' where id = draft;
  if found then raise exception 'Cross-owner edit was permitted'; end if;
  if public.publish_property(draft) then
    raise exception 'Cross-owner publish was permitted';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000003', true);
do $$
begin
  begin
    insert into public.properties (owner_id, title, city, address_line, listing_purpose, rental_price_monthly)
    values (auth.uid(), 'Tenant fixture', 'Amman', 'Fixture address', 'rent', 200.00);
    raise exception 'Tenant draft creation was permitted';
  exception when insufficient_privilege then null;
  end;
  if has_column_privilege(current_user, 'public.properties', 'status', 'update') then
    raise exception 'Status may be edited directly';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if has_column_privilege(current_user, 'public.profiles', 'id', 'select')
     or has_column_privilege(current_user, 'public.properties', 'address_line', 'select')
     or has_function_privilege(current_user, 'public.publish_property(uuid)', 'execute') then
    raise exception 'Anonymous role has a private privilege';
  end if;
  if exists (select 1 from public.properties where id = current_setting('fixture.draft_id')::uuid) then
    raise exception 'Anonymous role can see drafts';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', true);
do $$
declare
  draft uuid := current_setting('fixture.draft_id')::uuid;
begin
  if not public.publish_property(draft) then
    raise exception 'The verified owner was unable to publish';
  end if;
  if public.publish_property(draft) then
    raise exception 'The published draft transitioned more than once';
  end if;
end;
$$;

set local role anon;
do $$
begin
  if not exists (
    select 1 from public.properties
    where id = current_setting('fixture.draft_id')::uuid and status = 'available'
      and rental_price_monthly = 350.25 and title = 'G1 updated fixture'
  ) then
    raise exception 'Published fixture is missing from the public projection';
  end if;
end;
$$;

rollback;
