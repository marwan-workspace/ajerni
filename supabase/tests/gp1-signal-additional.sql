-- Additional synthetic scenarios. No independent or market labels.
begin;
insert into auth.users (id) values
  ('aa921111-0000-4000-8000-000000000001'),
  ('aa921111-0000-4000-8000-000000000002'),
  ('aa921111-0000-4000-8000-000000000003');
insert into public.profiles(id,full_name,role) values
  ('aa921111-0000-4000-8000-000000000001','Pair reviewer','admin'),
  ('aa921111-0000-4000-8000-000000000002','First owner','lessor'),
  ('aa921111-0000-4000-8000-000000000003','Second owner','lessor');
insert into ajerni_internal.listing_report_reviewers(profile_id)
values ('aa921111-0000-4000-8000-000000000001');

create temporary table pair_cases (
  scenario text primary key,
  referral boolean not null,
  second_city text not null,
  other_owner boolean not null,
  identical boolean not null,
  first_id uuid default gen_random_uuid(),
  second_id uuid default gen_random_uuid()
) on commit drop;
insert into pair_cases(scenario,referral,second_city,other_owner,identical) values
  ('A copied kitchen',true,'Amman',true,true),
  ('B unrelated repost of bedrooms',true,'Irbid',true,true),
  ('C duplicate fake address',true,'Salt',false,true),
  ('D misleading edited balcony',true,'Zarqa',true,false),
  ('E stolen exterior',true,'Madaba',true,true),
  ('F unauthorized same district repost',true,' amman ',true,true),
  ('G unrelated unit across cities',true,'Aqaba',true,true),
  ('H copied Arabic repost',true,'عمان',true,true),
  ('I licensed project cover',false,'Amman',true,true),
  ('J same unit language switch',false,'عمان',false,true),
  ('K district campaign',false,'Irbid',false,true),
  ('L agency banner',false,'Zarqa',false,true),
  ('M independent bedrooms',false,'Amman',true,false),
  ('N authorized franchise',false,'Aqaba',true,true),
  ('O new photos',false,'Irbid',false,false),
  ('P common floorplan',false,'Amman',false,true),
  ('Q approved pool image',false,' amman ',true,true),
  ('R different balconies',false,'Amman',false,false),
  ('S independent kitchens',false,'Madaba',true,false),
  ('T updated photos',false,'Salt',true,false);

insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,status,rental_price_monthly)
select v.id, case when v.other_owner then 'aa921111-0000-4000-8000-000000000003'::uuid
  else 'aa921111-0000-4000-8000-000000000002'::uuid end,
  'Apartment',v.city,'Synthetic private address','rent','available',350
from pair_cases p cross join lateral (values
  (p.first_id,'Amman',false),(p.second_id,p.second_city,p.other_owner)
) v(id,city,other_owner);
insert into public.listing_photo_uploads(property_id,owner_id,request_id,slot,content_type,expires_at,closed_at)
select id,owner_id,gen_random_uuid(),1,'image/png',now(),now()
from public.properties where owner_id in
  ('aa921111-0000-4000-8000-000000000002','aa921111-0000-4000-8000-000000000003');

-- Byte sentinels model identical or changed output from the media processor.
insert into ajerni_internal.listing_photos(id,property_id,position,image_bytes)
select u.id,u.property_id,1,decode('524946460000000057454250aa92','hex')
  || convert_to(left(p.scenario,1),'UTF8')
  || case when p.identical or u.property_id=p.first_id then decode('00','hex') else decode('01','hex') end
from public.listing_photo_uploads u join pair_cases p on u.property_id in (p.first_id,p.second_id);

-- Invoke the real queue under an assigned staff session. Evaluate an alternative
-- only in the isolated fixture, without exposing uploader information to staff.
set local role authenticated;
select set_config('request.jwt.claim.sub','aa921111-0000-4000-8000-000000000001',true);
do $$
begin
  perform set_config('fixture.staff_pairs',public.list_false_listing_signals()::text,true);
end $$;
reset role;

do $$
declare
  items jsonb := current_setting('fixture.staff_pairs')::jsonb->'items';
  r record;
begin
  if jsonb_array_length(items) is distinct from 9 then raise exception 'Queue size changed'; end if;
  for r in
    with predictions as (
      select p.referral,
        exists(select from jsonb_array_elements(items) x
          where (x#>>'{first,id}')::uuid=least(p.first_id,p.second_id)
          and (x#>>'{second,id}')::uuid=greatest(p.first_id,p.second_id)) as served,
        a.owner_id<>b.owner_id and f.content_sha256=g.content_sha256 as cross_owner,
        lower(trim(b.city)) not in ('amman','عمان') and f.content_sha256=g.content_sha256 as city_alias
      from pair_cases p
      join public.properties a on a.id=p.first_id
      join public.properties b on b.id=p.second_id
      join ajerni_internal.listing_photos f on f.property_id=a.id
      join ajerni_internal.listing_photos g on g.property_id=b.id
    )
    select rule, count(*) filter(where flag and referral) tp,
      count(*) filter(where flag and not referral) fp,
      count(*) filter(where not flag and not referral) tn,
      count(*) filter(where not flag and referral) fn
    from predictions cross join lateral (values ('served',served),('owner',cross_owner),('alias',city_alias)) v(rule,flag)
    group by rule
  loop
    raise notice 'New 20 pairs % TP % FP % TN % FN %',r.rule,r.tp,r.fp,r.tn,r.fn;
    if (r.rule='served' and (r.tp,r.fp,r.tn,r.fn)<>(5,4,8,3))
      or (r.rule='owner' and (r.tp,r.fp,r.tn,r.fn)<>(6,3,9,2))
      or (r.rule='alias' and (r.tp,r.fp,r.tn,r.fn)<>(4,3,9,4))
    then raise exception 'Unexpected referral distribution'; end if;
  end loop;
end $$;
rollback;
