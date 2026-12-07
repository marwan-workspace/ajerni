begin;

-- Existing rows can be inventoried separately. New or modified rows obey
-- the same purpose/price and required-text rules as the REST API.
alter table public.properties add constraint properties_g1_listing_fields check (
  length(btrim(title)) between 1 and 200
  and length(btrim(city)) between 1 and 100
  and length(btrim(address_line)) between 1 and 500
  and (description is null or length(description) <= 4000)
  and ((listing_purpose in ('rent', 'both')) = (rental_price_monthly is not null))
  and ((listing_purpose in ('sale', 'both')) = (sale_price is not null))
) not valid;

-- Status and ownership are intentionally excluded from direct updates.
grant insert (owner_id, title, description, city, address_line, listing_purpose,
  rental_price_monthly, sale_price)
  on public.properties to authenticated;
grant update (title, description, city, address_line, listing_purpose,
  rental_price_monthly, sale_price)
  on public.properties to authenticated;

create policy properties_select_own_draft on public.properties
  for select to authenticated
  using (status = 'draft' and owner_id = (select auth.uid()));

create policy properties_insert_own_draft on public.properties
  for insert to authenticated
  with check (
    owner_id = (select auth.uid()) and status = 'draft'
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and role = 'lessor'
    )
  );

create policy properties_update_own_draft on public.properties
  for update to authenticated
  using (
    owner_id = (select auth.uid()) and status = 'draft'
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and role = 'lessor'
    )
  )
  with check (owner_id = (select auth.uid()) and status = 'draft');

-- This single transition is the only authenticated path to publish a draft.
create function public.publish_property(property_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'lessor' and is_verified
  ) then
    raise exception 'Verified lessor profile required' using errcode = '42501';
  end if;

  update public.properties
  set status = 'available', updated_at = now()
  where id = property_id and owner_id = auth.uid() and status = 'draft';
  return found;
end;
$$;

revoke all on function public.publish_property(uuid) from public, anon, authenticated;
grant execute on function public.publish_property(uuid) to authenticated;

commit;
