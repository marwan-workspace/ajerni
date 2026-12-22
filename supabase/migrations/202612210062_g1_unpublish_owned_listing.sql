begin;

-- Lets an owner move an available listing back to draft so its title, address and
-- price become editable again, mirroring the commitment checks already used by
-- archive_owned_property so a listing with an open offer, contract or upcoming
-- viewing cannot be pulled out from under those participants.
create function public.unpublish_owned_property(p_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  listing_status public.property_status;
begin
  select status into listing_status from public.properties
    where id = p_id and owner_id = auth.uid() for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  if listing_status = 'draft' then return; end if;

  if listing_status <> 'available' or exists (
      select 1 from public.rental_offers where property_id = p_id and status in ('pending', 'countered')
    ) or exists (
      select 1 from public.contracts where property_id = p_id and status in ('draft', 'pending_signatures', 'active', 'disputed')
    ) or exists (
      select 1 from public.viewing_appointments v join public.listing_conversations c on c.id = v.conversation_id
      where c.property_id = p_id and v.status in ('requested', 'confirmed') and v.ends_at > clock_timestamp()
    ) then raise exception 'Listing has an active commitment or cannot be unpublished'; end if;

  update public.properties set status = 'draft', updated_at = clock_timestamp() where id = p_id;
end;
$$;

revoke all on function public.unpublish_owned_property(uuid) from public, anon, authenticated;
grant execute on function public.unpublish_owned_property(uuid) to authenticated;

commit;
