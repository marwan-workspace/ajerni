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
