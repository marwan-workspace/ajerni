-- Private account pictures, shown only to the person and to people they share a
-- listing conversation with. Safe to run again on a stack that already has it.
begin;
set local lock_timeout = '5s';

create table if not exists ajerni_internal.profile_pictures (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  webp bytea not null check (octet_length(webp) between 12 and 131072),
  updated_at timestamptz not null default statement_timestamp()
);
alter table ajerni_internal.profile_pictures enable row level security;
revoke all on ajerni_internal.profile_pictures from public, anon, authenticated;

-- The API resizes and re-encodes the image before calling this.
create or replace function public.store_profile_picture(p_actor uuid, p_webp text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  image_bytes bytea;
begin
  if p_actor is null or p_webp is null or char_length(p_webp) > 174764 then
    raise exception 'Invalid picture' using errcode = '23514';
  end if;
  image_bytes := decode(p_webp, 'base64');
  if octet_length(image_bytes) not between 12 and 131072 or
     substring(image_bytes from 1 for 4) <> decode('52494646', 'hex') or
     substring(image_bytes from 9 for 4) <> decode('57454250', 'hex') then
    raise exception 'Invalid picture' using errcode = '23514';
  end if;
  -- A new address each time, so apps never keep showing the old picture.
  update public.profiles
    set avatar_url = 'profiles/' || id || '/picture?v=' || gen_random_uuid(), updated_at = now()
    where id = p_actor;
  if not found then raise exception 'Profile unavailable' using errcode = 'P0002'; end if;
  insert into ajerni_internal.profile_pictures(profile_id, webp) values (p_actor, image_bytes)
    on conflict (profile_id) do update set webp = excluded.webp, updated_at = statement_timestamp();
end;
$$;

create or replace function public.remove_my_profile_picture()
returns void language plpgsql security definer set search_path = '' as $$
begin
  update public.profiles set avatar_url = null, updated_at = now() where id = auth.uid();
  if not found then raise exception 'Profile unavailable' using errcode = 'P0002'; end if;
  delete from ajerni_internal.profile_pictures where profile_id = auth.uid();
end;
$$;

-- Null for a missing picture and for a stranger alike.
create or replace function public.read_profile_picture(p_profile uuid)
returns text language sql stable security definer set search_path = '' as $$
  select encode(picture.webp, 'base64')
  from ajerni_internal.profile_pictures picture
  where picture.profile_id = p_profile and (
    p_profile = auth.uid() or exists (
      select 1 from public.listing_conversations c
      where (c.inquirer_id = auth.uid() and c.owner_id = p_profile)
         or (c.owner_id = auth.uid() and c.inquirer_id = p_profile)
    )
  );
$$;

-- The other person in each of the caller's own conversations.
create or replace function public.conversation_contacts(p_ids uuid[])
returns table (conversation_id uuid, full_name text, avatar_url text)
language sql stable security definer set search_path = '' as $$
  select c.id, person.full_name, case when picture.profile_id is null then null else person.avatar_url end
  from public.listing_conversations c
  join public.profiles person
    on person.id = case when c.owner_id = auth.uid() then c.inquirer_id else c.owner_id end
  left join ajerni_internal.profile_pictures picture on picture.profile_id = person.id
  where c.id = any (p_ids) and auth.uid() in (c.inquirer_id, c.owner_id);
$$;

revoke all on function public.store_profile_picture(uuid, text), public.remove_my_profile_picture(),
  public.read_profile_picture(uuid), public.conversation_contacts(uuid[])
  from public, anon, authenticated;
grant execute on function public.remove_my_profile_picture(), public.read_profile_picture(uuid),
  public.conversation_contacts(uuid[]) to authenticated;
grant execute on function public.store_profile_picture(uuid, text) to service_role;
notify pgrst, 'reload schema';
commit;
