begin;

create function public.has_listing_moderation_access()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from ajerni_internal.listing_report_reviewers
    where profile_id = (select auth.uid()) and revoked_at is null
  )
$$;

revoke all on function public.has_listing_moderation_access() from public, anon, authenticated;
grant execute on function public.has_listing_moderation_access() to authenticated;

commit;
