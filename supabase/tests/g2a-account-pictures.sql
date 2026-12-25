-- Disposable synthetic data only. Pictures and names stay between chat participants.
begin;
insert into auth.users(id) values
  ('be720000-0000-4000-8000-000000000001'),
  ('be720000-0000-4000-8000-000000000002'),
  ('be720000-0000-4000-8000-000000000003');
insert into public.profiles(id, full_name, role) values
  ('be720000-0000-4000-8000-000000000001','Picture owner','lessor'),
  ('be720000-0000-4000-8000-000000000002','Picture inquirer','tenant'),
  ('be720000-0000-4000-8000-000000000003','Picture outsider','tenant');
insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
values ('be720000-0000-4000-8000-000000000011','be720000-0000-4000-8000-000000000001',
        'Picture listing','Amman','Synthetic address','rent',350,'available');

do $$
declare
  owner uuid := 'be720000-0000-4000-8000-000000000001';
  webp text := encode(decode('524946460400000057454250','hex'),'base64');
  first_address text;
begin
  if has_function_privilege('authenticated','public.store_profile_picture(uuid,text)','execute')
     or has_function_privilege('anon','public.read_profile_picture(uuid)','execute')
     or has_function_privilege('anon','public.conversation_contacts(uuid[])','execute')
     or has_table_privilege('authenticated','ajerni_internal.profile_pictures','select') then
    raise exception 'Picture privilege regression';
  end if;
  perform public.store_profile_picture(owner, webp);
  select avatar_url into first_address from public.profiles where id = owner;
  perform public.store_profile_picture(owner, webp);
  if first_address is null or first_address = (select avatar_url from public.profiles where id = owner) then
    raise exception 'A new picture kept the old address';
  end if;
  begin
    perform public.store_profile_picture(owner, encode('not an image at all','base64'));
    raise exception 'Stored something that is not an image';
  exception when check_violation then null; end;
end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','be720000-0000-4000-8000-000000000002',true);
do $$
declare
  owner uuid := 'be720000-0000-4000-8000-000000000001';
  thread uuid;
  contact record;
begin
  if public.read_profile_picture(owner) is not null then raise exception 'Stranger read a picture'; end if;
  thread := public.open_listing_conversation('be720000-0000-4000-8000-000000000011');
  if public.read_profile_picture(owner) is null then raise exception 'Participant cannot see the picture'; end if;
  select * into strict contact from public.conversation_contacts(array[thread]);
  if contact.full_name <> 'Picture owner' or contact.avatar_url is null then raise exception 'Wrong contact'; end if;

  perform set_config('request.jwt.claim.sub',owner::text,true);
  select * into strict contact from public.conversation_contacts(array[thread]);
  if contact.full_name <> 'Picture inquirer' or contact.avatar_url is not null then raise exception 'Wrong contact for owner'; end if;

  perform set_config('request.jwt.claim.sub','be720000-0000-4000-8000-000000000003',true);
  if exists (select from public.conversation_contacts(array[thread]))
     or public.read_profile_picture(owner) is not null then
    raise exception 'Outsider saw a chat participant';
  end if;

  perform set_config('request.jwt.claim.sub',owner::text,true);
  perform public.remove_my_profile_picture();
  perform public.remove_my_profile_picture();
  if public.read_profile_picture(owner) is not null
     or (select avatar_url from public.profiles where id = owner) is not null then
    raise exception 'Picture was not removed';
  end if;
end $$;
rollback;
