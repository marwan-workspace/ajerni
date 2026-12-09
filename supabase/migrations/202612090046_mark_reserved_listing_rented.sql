begin;

create function public.mark_owned_property_rented(p_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  listing public.properties%rowtype;
  jordan_today date := (statement_timestamp() at time zone 'Asia/Amman')::date;
begin
  select * into listing from public.properties where id = p_id and owner_id = actor for update;
  if not found then raise exception 'Listing not found' using errcode = 'P0002'; end if;

  perform 1 from public.profiles where id = actor and role = 'lessor' and is_verified for share;
  if not found then raise exception 'Verified lessor profile required' using errcode = '42501'; end if;
  if listing.status = 'rented' then return; end if;
  if listing.status <> 'reserved' or listing.listing_purpose not in ('rent','both') then
    raise exception 'A reserved rental listing is required';
  end if;

  perform 1 from public.contracts c join public.rental_offers o
    on o.id = c.offer_id and o.accepted_revision = c.accepted_offer_revision
  where c.property_id = p_id and o.property_id = p_id
    and c.lessor_id = actor and o.lessor_id = actor and c.tenant_id = o.bidder_id
    and c.agreement_type = 'rent' and c.status = 'active' and o.status = 'accepted'
    and c.start_date <= jordan_today and (c.end_date is null or c.end_date >= jordan_today)
  for share of c, o;
  if not found then raise exception 'No matching current active rental agreement'; end if;

  update public.properties set status = 'rented', updated_at = clock_timestamp() where id = p_id;
end;
$$;

revoke all on function public.mark_owned_property_rented(uuid) from public, anon, authenticated;
grant execute on function public.mark_owned_property_rented(uuid) to authenticated;

commit;
