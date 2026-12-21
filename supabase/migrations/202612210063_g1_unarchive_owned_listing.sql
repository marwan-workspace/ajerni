begin;

-- Lets an owner restore an archived listing back to draft so it can be
-- edited and republished. No commitment checks are needed here: a listing
-- can only reach 'archived' once it already had none, and it stays hidden
-- from discovery and new offers/viewings/contracts the whole time it's archived.
create function public.unarchive_owned_property(p_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  listing_status public.property_status;
begin
  select status into listing_status from public.properties
    where id = p_id and owner_id = auth.uid() for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  if listing_status = 'draft' then return; end if;
  if listing_status <> 'archived' then
    raise exception 'Only an archived listing can be restored' using errcode = 'P0001';
  end if;

  update public.properties set status = 'draft', updated_at = clock_timestamp() where id = p_id;
end;
$$;

revoke all on function public.unarchive_owned_property(uuid) from public, anon, authenticated;
grant execute on function public.unarchive_owned_property(uuid) to authenticated;

commit;
