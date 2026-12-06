-- Apply after schema.sql on a clean seed or after confirming the deployed baseline.
-- Confirm effective privileges (including grants inherited from custom roles).
begin;

drop policy if exists "Public profiles are viewable by everyone" on public.profiles;
revoke all privileges on table public.profiles from public, anon, authenticated;
revoke select (id, full_name, phone_number, national_id, role, avatar_url, is_verified, created_at, updated_at)
  on public.profiles from public, anon, authenticated;
grant select (id, full_name, role, avatar_url, is_verified, created_at)
  on public.profiles to authenticated;
create policy profiles_select_self on public.profiles
  for select to authenticated using (id = (select auth.uid()));

drop policy if exists "Available properties are viewable by everyone" on public.properties;
revoke all privileges on table public.properties from public, anon, authenticated;
revoke select (id, owner_id, title, description, listing_purpose, status,
  rental_price_monthly, sale_price, security_deposit, city, address_line,
  latitude, longitude, amenities, created_at, updated_at)
  on public.properties from public, anon, authenticated;
grant select (id, title, description, city, listing_purpose, status,
  rental_price_monthly, sale_price)
  on public.properties to anon, authenticated;
create policy properties_select_available on public.properties
  for select to anon, authenticated using (status = 'available');
alter table public.properties alter column status set default 'draft';

commit;
