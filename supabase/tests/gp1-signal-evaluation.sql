-- Controlled pair labels assess suspicious reuse, not an owner's intent.
begin;
insert into auth.users (id,email,email_confirmed_at) values
('aa901111-0000-4000-8000-000000000001','signal-eval-staff@example.test',now()),
('aa901111-0000-4000-8000-000000000002','signal-eval-owner@example.test',now());

insert into public.profiles(id,full_name,role) values
('aa901111-0000-4000-8000-000000000001','Synthetic reviewer','admin'),
('aa901111-0000-4000-8000-000000000002','Synthetic owner','lessor');

insert into ajerni_internal.listing_report_reviewers(profile_id)
values('aa901111-0000-4000-8000-000000000001');

-- Each pair has a different binary fixture. Use a separate byte for the
-- independent photographs. Cases 5 and 6 check visibility/conflicts only.
insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,status,rental_price_monthly)
select ('aa901111-0000-4000-8001-'||lpad(i::text,12,'0'))::uuid,
case when i=12 then 'aa901111-0000-4000-8000-000000000001'::uuid
else 'aa901111-0000-4000-8000-000000000002'::uuid end,
'Fixture '||i,
case when i%2=1 or i in(6,14) then 'Amman' else 'Irbid' end,
'Demo','rent','available',350 from generate_series(1,14) i;

update public.properties set status='archived' where id='aa901111-0000-4000-8001-000000000010';

insert into public.listing_photo_uploads(property_id,owner_id,request_id,slot,content_type,expires_at,closed_at)
select id,owner_id,gen_random_uuid(),1,'image/png',now(),now()
from public.properties where id::text like 'aa901111-0000-4000-8001-%';

insert into ajerni_internal.listing_photos(id,property_id,position,image_bytes)
select id,property_id,1,decode('524946460000000057454250aa90','hex')
|| int4send(case when i=8 then 80 else (i+1)/2 end)
from public.listing_photo_uploads cross join lateral
(select right(property_id::text,2)::int as i) seq
where property_id::text like 'aa901111-0000-4000-8001-%';

set local role authenticated;
do $$
declare signals jsonb;
  item record;
  flagged boolean;
  tp int:=0;
  fp int:=0;
  tn int:=0;
  fn int:=0;
begin
  perform set_config('request.jwt.claim.sub','aa901111-0000-4000-8000-000000000001',true);
  signals:=public.list_false_listing_signals();
  for item in select * from (values
    (1,'Copied across cities',true),
    (2,'Legitimate shared promotional graphic',false),
    (3,'Copied within one city',true),
    (4,'Distinct property photographs',false),
    (5,'Archived',null),
    (6,'Assigned reviewer owns one listing',null),
    (7,'Same-city legitimate reuse',false)
  ) labels(pair,label,positive) loop
    select exists(select from jsonb_array_elements(signals->'items') signal
    where signal#>>'{first,id}'='aa901111-0000-4000-8001-'||lpad((item.pair*2-1)::text,12,'0')
    and signal#>>'{second,id}'='aa901111-0000-4000-8001-'||lpad((item.pair*2)::text,12,'0')) into flagged;
    if item.positive is null then
      if flagged then raise exception 'Excluded pair leaked: %', item.label; end if;
    elsif flagged and item.positive then tp:=tp+1;
    elsif flagged then fp:=fp+1;
    elsif item.positive then fn:=fn+1;
    else tn:=tn+1;
    end if;
  end loop;
  raise notice 'Synthetic pair evaluation TP %, FP %, TN %, FN %',tp,fp,tn,fn;
  if (tp,fp,tn,fn)<>(1,1,2,1) then raise exception 'Review changed signal behavior'; end if;
end $$;

reset role;
-- The detector is a suggestion for human review. Even the true positive
-- and the shared promotional image must retain their original visibility.
do $$
begin
  if (select count(*) from public.properties
      where id::text like 'aa901111-0000-4000-8001-%'
        and status::text = case when id = 'aa901111-0000-4000-8001-000000000010'
          then 'archived' else 'available' end) <> 14 then
    raise exception 'Signal evaluation changed listing visibility';
  end if;
end $$;
rollback;

-- A second synthetic cohort, labeled by a separate reviewer from scenario
-- descriptions before running either rule. The original five cases stay above.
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
  ('A authorized leasing banner',false,'Irbid',false,true),
  ('B copied interior within city',true,'Amman',true,true),
  ('C independent exteriors',false,'Zarqa',true,false),
  ('D copied image across cities',true,'Irbid',true,true),
  ('E approved common courtyard',false,'Amman',true,true),
  ('F altered misleading image',true,'Salt',true,false),
  ('G authorized regional brochure',false,'Madaba',true,true),
  ('H unrelated interior across cities',true,'Aqaba',true,true),
  ('I legitimate renewal repost',false,' amman ',false,true),
  ('J distinct projects',false,'Irbid',true,false);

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
  result record;
begin
  if jsonb_array_length(items) is distinct from 4 then
    raise exception 'Unexpected reviewer workload or duplicate rows';
  end if;
  for result in
    with predictions as (
      select p.scenario,p.referral,
        exists (select from jsonb_array_elements(items) item
          where (item#>>'{first,id}')::uuid=least(p.first_id,p.second_id)
            and (item#>>'{second,id}')::uuid=greatest(p.first_id,p.second_id)
            and item->>'reason'='same_photo_different_city') as served,
        (a.owner_id<>b.owner_id and x.content_sha256=y.content_sha256) as shadow
      from pair_cases p
      join public.properties a on a.id=p.first_id
      join public.properties b on b.id=p.second_id
      join ajerni_internal.listing_photos x on x.property_id=a.id
      join ajerni_internal.listing_photos y on y.property_id=b.id
      where a.status='available' and b.status='available'
    )
    select rule,
      count(*) filter (where flagged and referral) as tp,
      count(*) filter (where flagged and not referral) as fp,
      count(*) filter (where not flagged and not referral) as tn,
      count(*) filter (where not flagged and referral) as fn
    from predictions cross join lateral (values
      ('served_city',served),('offline_owner',shadow)
    ) comparison(rule,flagged)
    group by rule order by rule
  loop
    if (result.rule='served_city' and (result.tp,result.fp,result.tn,result.fn)<>(2,2,4,2))
      or (result.rule='offline_owner' and (result.tp,result.fp,result.tn,result.fn)<>(3,2,4,1))
    then raise exception 'Unexpected classification or altered listing visibility for %',result.rule; end if;
    raise notice '% TP % FP % TN % FN % precision_pct % recall_pct % F1_pct % reviews %/10',
      result.rule,result.tp,result.fp,result.tn,result.fn,
      round(100.0*result.tp/(result.tp+result.fp),1),
      round(100.0*result.tp/(result.tp+result.fn),1),
      round(200.0*result.tp/(2*result.tp+result.fp+result.fn),1),
      result.tp+result.fp;
  end loop;
  if not found then raise exception 'Cohort unavailable'; end if;
end $$;
rollback;
