begin;

-- An email-verified account does not need to share a phone number to create a profile.
alter table public.profiles alter column phone_number drop not null;

create function public.provision_my_profile(p_full_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  normalized_name text := regexp_replace(p_full_name, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  existing_name text;
begin
  perform 1 from auth.users where id = actor and (
    (email is not null and email_confirmed_at is not null) or
    (phone is not null and phone_confirmed_at is not null)
  ) for key share;
  if not found then
    raise exception 'A verified account is required' using errcode = '42501';
  end if;

  if normalized_name is null or char_length(normalized_name) not between 1 and 150
     or normalized_name ~ '[[:cntrl:]]' then
    raise exception 'Invalid profile name' using errcode = '23514';
  end if;

  insert into public.profiles (id, full_name, role, is_verified)
    values (actor, normalized_name, 'tenant', false)
    on conflict (id) do nothing;

  select full_name into existing_name from public.profiles where id = actor;
  if existing_name is distinct from normalized_name then
    raise exception 'Profile already initialized' using errcode = 'P0001';
  end if;
end;
$$;

revoke all on function public.provision_my_profile(text) from public, anon, authenticated;
grant execute on function public.provision_my_profile(text) to authenticated;

commit;
