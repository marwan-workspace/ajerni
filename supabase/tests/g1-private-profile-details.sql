begin;
insert into auth.users(id,email,email_confirmed_at) values
 ('be670000-0000-4000-8000-000000000001','details-a@example.test',now()),
 ('be670000-0000-4000-8000-000000000002','details-b@example.test',now());
insert into public.profiles(id,full_name,role) values
 ('be670000-0000-4000-8000-000000000001','Person A','lessor'),
 ('be670000-0000-4000-8000-000000000002','Person B','tenant');
set local role authenticated;
select set_config('request.jwt.claim.sub','be670000-0000-4000-8000-000000000001',true);
do $$
declare
  saved jsonb;
begin
  if has_function_privilege('anon','public.my_profile_details()','execute')
     or has_function_privilege('anon','public.save_my_profile_details(text,text,text)','execute')
     or has_column_privilege('authenticated','public.profiles','contact_city','select') then
    raise exception 'Private contact privilege regression';
  end if;
  saved:=public.save_my_profile_details('Name A','+962790000067','Amman');
  if saved <> '{"fullName":"Name A","mobile":"+962790000067","city":"Amman"}'::jsonb
    or public.my_profile_details() is distinct from saved then raise exception 'Contact round trip failed'; end if;
  begin
    perform public.save_my_profile_details('Bad','123','');
    raise exception 'Malformed mobile accepted';
  exception when check_violation then null; end;
  if public.my_profile_details() is distinct from saved then raise exception 'Bad write changed profile'; end if;
  perform set_config('request.jwt.claim.sub','be670000-0000-4000-8000-000000000002',true);
  if public.my_profile_details() <> '{"fullName":"Person B","mobile":"","city":""}'::jsonb then
    raise exception 'Contact details crossed accounts'; end if;
  begin
    perform public.save_my_profile_details('Changed','+962790000067','');
    raise exception 'Duplicate mobile accepted';
  exception when sqlstate 'P0001' then
    if sqlerrm <> 'Unable to save details' then raise; end if;
  end;
  if public.my_profile_details()->>'fullName' <> 'Person B' then raise exception 'Rename not rolled back'; end if;
  perform set_config('request.jwt.claim.sub','be670000-0000-4000-8000-000000000001',true);
  perform public.save_my_profile_details('Name A','','');
  if public.my_profile_details()->>'mobile' <> '' then raise exception 'Clear failed'; end if;
end $$;
rollback;
