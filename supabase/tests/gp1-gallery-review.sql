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


-- Synthetic review labels. The second listing in each pair may reuse zero,
-- one or two distinct photos, or repeat a single file in two positions.
create temporary table scenarios(
  n int primary key, city text, other_owner boolean, matches int, referral boolean,
  first_id uuid default gen_random_uuid(), second_id uuid default gen_random_uuid()
) on commit drop;
insert into scenarios(n,city,other_owner,matches,referral) values
  (1,'Amman',true,2,true),     -- copied kitchen and bedrooms
  (2,' amman ',true,2,true),   -- repost under another account
  (3,'Amman',true,1,false),    -- shared entrance
  (4,'Amman',true,1,true),     -- one stolen photo
  (5,'Amman',false,2,false),   -- same landlord renewal
  (6,'Amman',true,2,false),    -- licensed gallery
  (7,'Irbid',true,2,true),     -- copied gallery, conflicting city
  (8,'Irbid',false,1,false),   -- common agency cover
  (9,'Irbid',true,0,false),    -- independent images
  (10,'Amman',true,0,true),    -- edited copy
  (11,'Amman',true,1,false),   -- same logo twice
  (12,'Zarqa',true,1,true);    -- copied living room

insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,status,rental_price_monthly)
select v.id, case when v.other_owner then 'aa921111-0000-4000-8000-000000000003'::uuid
  else 'aa921111-0000-4000-8000-000000000002'::uuid end,
  'Apartment',v.city,'Private test address','rent','available',350
from scenarios p cross join lateral (values
  (p.first_id,'Amman',false),(p.second_id,p.city,p.other_owner)
) v(id,city,other_owner);
insert into public.listing_photo_uploads(property_id,owner_id,request_id,slot,content_type,expires_at,closed_at)
select x.id,x.owner_id,gen_random_uuid(),slot,'image/png',now(),now()
from public.properties x join scenarios p on x.id in (p.first_id,p.second_id)
cross join generate_series(1,2) slot;
insert into ajerni_internal.listing_photos(id,property_id,position,image_bytes)
select u.id,u.property_id,u.slot,decode('524946460000000057454250aa93','hex') || int4send(p.n*10+
  case when p.n=11 then 1 when u.property_id=p.first_id or u.slot<=p.matches then u.slot else u.slot+2 end)
from public.listing_photo_uploads u join scenarios p on u.property_id in (p.first_id,p.second_id);
grant select on scenarios to authenticated;
set local role authenticated;
do $$
declare v jsonb; flags int[]; enhanced boolean;
begin
  perform set_config('request.jwt.claim.sub','aa921111-0000-4000-8000-000000000002',true);
  begin
    perform public.list_listing_photo_reuse();
    raise exception 'Unassigned reviewer saw gallery flags';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claim.sub','aa921111-0000-4000-8000-000000000001',true);
  foreach enhanced in array array[false,true] loop
    v:=case when enhanced then public.list_listing_photo_reuse() else public.list_false_listing_signals() end;
    select array_agg(n order by n) into flags from scenarios s
      join jsonb_array_elements(v->'items') x on (x#>>'{first,id}')::uuid=least(s.first_id,s.second_id)
        and (x#>>'{second,id}')::uuid=greatest(s.first_id,s.second_id)
      where x->>'reason'=case when n in (7,8,12) then 'same_photo_different_city' else 'shared_gallery' end;
    -- Derive true and false referrals from the labelled pairs.
    if (select count(*) from scenarios where referral and n=any(flags))
         <> (case when enhanced then 4 else 2 end)
       or (select count(*) from scenarios where not referral and n=any(flags))
         <> (case when enhanced then 2 else 1 end) then
      raise exception 'Unexpected referral counts';
    end if;
    if flags is distinct from (case when enhanced then array[1,2,6,7,8,12] else array[7,8,12] end)
       or jsonb_array_length(v->'items')<>cardinality(flags)
       or v::text ~* 'owner|private|sha256|fingerprint|image_bytes' then
      raise exception 'Invalid gallery review result'; end if;
  end loop;
end $$;
reset role;
update ajerni_internal.listing_report_reviewers set revoked_at=now()
where profile_id='aa921111-0000-4000-8000-000000000001';
set local role authenticated;
do $$ begin
  begin perform public.list_listing_photo_reuse();
    raise exception 'Revoked reviewer still authorized';
  exception when insufficient_privilege then null; end;
end $$;
rollback;
