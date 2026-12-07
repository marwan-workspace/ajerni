begin;

create index properties_owner_page_idx on public.properties (owner_id, id);
create index rental_offers_open_property_idx on public.rental_offers (property_id)
  where status in ('pending', 'countered');
create index contracts_open_property_idx on public.contracts (property_id)
  where status in ('draft', 'pending_signatures', 'active', 'disputed');

create function public.read_owned_properties(p_cursor uuid, p_id uuid, p_status public.property_status, p_limit integer)
returns table (id uuid, title varchar, description text, city varchar, listing_purpose public.listing_type,
  rental_price_monthly numeric, sale_price numeric, address_line text, status public.property_status)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if p_limit is null or p_limit not between 1 and 51 then
    raise exception 'Invalid owner listing page' using errcode = '23514';
  end if;
  return query
    select p.id,p.title,p.description,p.city,p.listing_purpose,p.rental_price_monthly,p.sale_price,p.address_line,p.status
    from public.properties p where p.owner_id = (select auth.uid())
      and (p_cursor is null or p.id > p_cursor) and (p_id is null or p.id = p_id)
      and (p_status is null or p.status = p_status)
    order by p.id limit p_limit;
end;
$$;

create function public.archive_owned_property(p_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  listing_status public.property_status;
begin
  select status into listing_status from public.properties
    where id = p_id and owner_id = auth.uid() for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;
  if listing_status = 'archived' then return; end if;

  if listing_status not in ('draft', 'available') or exists (
      select 1 from public.rental_offers where property_id = p_id and status in ('pending', 'countered')
    ) or exists (
      select 1 from public.contracts where property_id = p_id and status in ('draft', 'pending_signatures', 'active', 'disputed')
    ) or exists (
      select 1 from public.viewing_appointments v join public.listing_conversations c on c.id = v.conversation_id
      where c.property_id = p_id and v.status in ('requested', 'confirmed') and v.ends_at > clock_timestamp()
    ) then raise exception 'Listing has an active commitment or cannot be archived'; end if;

  update public.properties set status = 'archived', updated_at = clock_timestamp() where id = p_id;
end;
$$;

-- Serialize new viewing commitments with archive on the property row. Keep existing
-- requests readable and allow the participants to cancel or decline them.
create function ajerni_internal.check_listing_viewing_can_open()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  listing_status public.property_status;
begin
  if new.status not in ('requested', 'confirmed') then return new; end if;
  select p.status into strict listing_status from public.properties p
    join public.listing_conversations c on c.property_id = p.id where c.id = new.conversation_id for share of p;
  if listing_status = 'archived' then raise exception 'Listing is archived'; end if;
  return new;
end;
$$;

create trigger viewing_listing_available before insert or update of status on public.viewing_appointments
  for each row execute function ajerni_internal.check_listing_viewing_can_open();

revoke all on function ajerni_internal.check_listing_viewing_can_open() from public, anon, authenticated;
revoke all on function public.read_owned_properties(uuid,uuid,public.property_status,integer),
  public.archive_owned_property(uuid) from public, anon, authenticated;
grant execute on function public.read_owned_properties(uuid,uuid,public.property_status,integer),
  public.archive_owned_property(uuid) to authenticated;

commit;
