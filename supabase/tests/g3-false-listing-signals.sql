begin;

insert into auth.users(id, email, email_confirmed_at) values
  ('af970000-0000-4000-8000-000000000001','signals-reviewer@example.test',now()),
  ('af970000-0000-4000-8000-000000000002','signals-owner@example.test',now());
insert into public.profiles(id,full_name,role) values
  ('af970000-0000-4000-8000-000000000001','Synthetic staff','admin'),
  ('af970000-0000-4000-8000-000000000002','Synthetic owner','lessor');
insert into ajerni_internal.listing_report_reviewers(profile_id)
values ('af970000-0000-4000-8000-000000000001');

insert into public.properties (id, owner_id, title, city, address_line, listing_purpose, status, rental_price_monthly) values
  ('af970000-0000-4000-8000-000000000011','af970000-0000-4000-8000-000000000002','First fixture','Amman','Private address','rent','available',350),
  ('af970000-0000-4000-8000-000000000012','af970000-0000-4000-8000-000000000002','Second fixture','Irbid','Private address','rent','available',400),
  ('af970000-0000-4000-8000-000000000013','af970000-0000-4000-8000-000000000002','Same city one','Amman','Private address','rent','available',350),
  ('af970000-0000-4000-8000-000000000014','af970000-0000-4000-8000-000000000002','Same city two',' amman ','Private address','rent','available',350),
  ('af970000-0000-4000-8000-000000000015','af970000-0000-4000-8000-000000000002','Archived fixture','Zarqa','Private address','rent','archived',350),
  ('af970000-0000-4000-8000-000000000016','af970000-0000-4000-8000-000000000001','Review conflict','Salt','Private address','rent','available',350),
  ('af970000-0000-4000-8000-000000000017','af970000-0000-4000-8000-000000000002','Different photo','Zarqa','Private address','rent','available',350);

insert into public.listing_photo_uploads(
  property_id, owner_id, request_id, slot, content_type, expires_at, closed_at
)
select id, owner_id, gen_random_uuid(), 1, 'image/png', now(), now()
from public.properties where id::text like 'af970000-%';

insert into ajerni_internal.listing_photos(id, property_id, position, image_bytes)
select id, property_id, 1,
  decode(case
    when right(property_id::text, 2) in ('13','14') then '524946460100000057454250'
    when right(property_id::text, 2) = '17' then '524946460200000057454250'
    else '524946460000000057454250'
  end, 'hex')
from public.listing_photo_uploads where property_id::text like 'af970000-%';

set local role authenticated;
do $$
declare
  signals jsonb;
begin
  perform set_config('request.jwt.claim.sub', 'af970000-0000-4000-8000-000000000002', true);
  begin
    perform public.list_false_listing_signals();
    raise exception 'Unassigned account saw a signal';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claim.sub', 'af970000-0000-4000-8000-000000000001', true);
  signals := public.list_false_listing_signals();
  if signals <> '{
    "items": [{
      "reason": "same_photo_different_city",
      "first": {"id":"af970000-0000-4000-8000-000000000011","title":"First fixture","city":"Amman"},
      "second":{"id":"af970000-0000-4000-8000-000000000012","title":"Second fixture","city":"Irbid"}
    }]
  }'::jsonb then raise exception 'Unexpected or overbroad staff signal'; end if;
end $$;

reset role;
update ajerni_internal.listing_report_reviewers set revoked_at = now()
where profile_id = 'af970000-0000-4000-8000-000000000001';
set local role authenticated;
do $$ begin
  begin
    perform public.list_false_listing_signals();
    raise exception 'Revoked account saw a signal';
  exception when insufficient_privilege then null; end;
end $$;

rollback;
