-- Full profile editing is separate from the ordinary redacted profile response.
begin;
alter table public.profiles add column contact_city text
  check (contact_city is null or (char_length(contact_city) between 1 and 80 and contact_city !~ '[[:cntrl:]]'));
revoke select (contact_city), update (contact_city), insert (contact_city)
  on public.profiles from public, anon, authenticated;

create function ajerni_internal.my_profile_details()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  result jsonb;
begin
  if actor is null then raise exception 'Sign in required' using errcode='42501'; end if;
  select jsonb_build_object('fullName', full_name, 'mobile', coalesce(phone_number, ''),
                            'city', coalesce(contact_city, ''))
    into result from public.profiles where id = actor;
  if not found then raise exception 'Profile unavailable' using errcode='P0002'; end if;
  return result;
end;
$$;

create function ajerni_internal.save_my_profile_details(p_full_name text, p_mobile text, p_city text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  result jsonb;
begin
  if actor is null then raise exception 'Sign in required' using errcode='42501'; end if;
  if p_mobile is null or (p_mobile <> '' and p_mobile !~ '^[+]9627[789][0-9]{7}$')
     or p_city is null or char_length(p_city)>80 or p_city ~ '[[:cntrl:]]' then
    raise exception 'Invalid contact details' using errcode='23514';
  end if;
  -- Same transaction and name validation as the original name-only API.
  perform public.rename_my_profile(p_full_name);
  update public.profiles set phone_number=nullif(p_mobile,''),
    contact_city=nullif(btrim(p_city),''),
    updated_at=case when phone_number is distinct from nullif(p_mobile,'')
      or contact_city is distinct from nullif(btrim(p_city),'') then now() else updated_at end
    where id=actor
    returning jsonb_build_object('fullName', full_name, 'mobile', coalesce(phone_number, ''),
                                 'city', coalesce(contact_city, '')) into result;
  if not found then raise exception 'Profile unavailable' using errcode='P0002'; end if;
  return result;
exception when unique_violation then
  raise exception 'Unable to save details' using errcode='P0001';
end;
$$;

create function public.my_profile_details() returns jsonb
language sql stable security invoker set search_path = ''
RETURN ajerni_internal.my_profile_details();
create function public.save_my_profile_details(p_full_name text, p_mobile text, p_city text) returns jsonb
language sql security invoker set search_path = ''
RETURN ajerni_internal.save_my_profile_details(p_full_name,p_mobile,p_city);

revoke all on function public.my_profile_details(), public.save_my_profile_details(text,text,text),
  ajerni_internal.my_profile_details(), ajerni_internal.save_my_profile_details(text,text,text)
  from public, anon, authenticated;
grant execute on function public.my_profile_details(), public.save_my_profile_details(text,text,text),
  ajerni_internal.my_profile_details(), ajerni_internal.save_my_profile_details(text,text,text)
  to authenticated;
notify pgrst, 'reload schema';
commit;
