-- Expose owner-only read_owned_listing_specs so the owner editor can load
-- existing null or populated bedrooms, bathrooms, areaSqm, and propertyType
-- without altering read_owned_listing_discovery's existing JSON contract.
begin;

create or replace function public.read_owned_listing_specs(p_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_result jsonb;
begin
  if v_uid is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'bedrooms', d.bedrooms,
    'bathrooms', d.bathrooms,
    'areaSqm', d.area_sqm,
    'propertyType', d.property_type
  )
  into v_result
  from public.properties p
  left join ajerni_internal.listing_discovery d on d.property_id = p.id
  where p.id = p_id
    and p.owner_id = v_uid;

  if v_result is null then
    raise exception 'Listing not found' using errcode = 'P0002';
  end if;

  return v_result;
end;
$$;

revoke all on function public.read_owned_listing_specs(uuid) from public;
grant execute on function public.read_owned_listing_specs(uuid) to authenticated;

commit;
