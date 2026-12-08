begin;

create function public.rename_my_profile(p_full_name text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  normalized_name text := regexp_replace(p_full_name, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  result jsonb;
begin
  if actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if normalized_name is null or char_length(normalized_name) not between 1 and 150
     or normalized_name ~ '[[:cntrl:]]' then
    raise exception 'Invalid profile name' using errcode = '23514';
  end if;

  update public.profiles
  set full_name = normalized_name,
      updated_at = case when full_name is distinct from normalized_name then now() else updated_at end
  where id = actor
  returning jsonb_build_object(
    'id', id, 'full_name', full_name, 'role', role, 'avatar_url', avatar_url,
    'is_verified', is_verified, 'created_at', created_at
  ) into result;
  if not found then
    raise exception 'Profile not initialized' using errcode = 'P0002';
  end if;
  return result;
end;
$$;

revoke all on function public.rename_my_profile(text) from public, anon, authenticated;
grant execute on function public.rename_my_profile(text) to authenticated;

commit;
