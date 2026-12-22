-- Synthetic GP1 rentals for the local runner only. fixture_owner is the
-- authenticated demo owner, checked by seed-demo.mjs in this transaction.
-- Insert discovery only for NEW rows. Repeated seeds must preserve edits,
-- opt-outs, reservations, moderation holds and archives.
with samples(code, district, title_en, title_ar, sqm, rent, features, lat, lon) as (
  values
    (1, 'Jubeiha', 'One bedroom near campus', 'غرفة نوم قرب الجامعة', 65, 245, array['furnished','elevator'], 3202, 3590),
    (2, 'Jubeiha', 'Two bedrooms with balcony', 'غرفتا نوم مع شرفة', 105, 315, array['parking','balcony'], 3202, 3588),
    (3, 'Shmeisani', 'Furnished one bedroom', 'شقة مفروشة بغرفة نوم', 75, 340, array['furnished','parking','air_conditioning'], 3198, 3590),
    (4, 'Shmeisani', 'Two bedrooms on a quiet street', 'غرفتا نوم في شارع هادئ', 115, 420, array['elevator','parking'], null, null),
    (5, 'Khalda', 'Sunny two bedroom', 'شقة مشمسة بغرفتي نوم', 110, 375, array['parking','elevator','balcony'], 3200, 3584),
    (6, 'Khalda', 'Three bedrooms with parking', 'ثلاث غرف نوم مع موقف', 160, 540, array['parking','furnished','air_conditioning'], 3198, 3584),
    (7, 'Abdoun', 'Garden apartment', 'شقة مع حديقة', 150, 680, array['parking','air_conditioning'], 3194, 3588),
    (8, 'Abdoun', 'Furnished three bedroom', 'شقة مفروشة بثلاث غرف نوم', 185, 890, array['parking','elevator','balcony','furnished'], 3194, 3590),
    (9, 'Sweifieh', 'One bedroom with balcony', 'غرفة نوم مع شرفة', 85, 350, array['balcony','furnished'], 3196, 3586),
    (10, 'Sweifieh', 'Two bedrooms with elevator', 'غرفتا نوم مع مصعد', 126, 485, array['elevator','air_conditioning'], null, null),
    (11, 'Jabal Amman', 'Compact one bedroom', 'شقة صغيرة بغرفة نوم', 55, 285, array['balcony','furnished'], 3194, 3592),
    (12, 'Jabal Amman', 'Two bedrooms with terrace', 'غرفتا نوم مع تراس', 120, 475, array['parking','balcony','air_conditioning'], 3196, 3592)
), catalog as (
  select ('00dd7600-4452-4000-8000-' || lpad(code::text,12,'0'))::uuid as id, samples.*
  from samples
), added as (
  insert into public.properties
    (id, owner_id, title, description, city, address_line, listing_purpose, rental_price_monthly, status)
  select id, current_setting('ajerni.fixture_owner')::uuid,
         '[Demo] ' || title_en || ' · ' || district || ' · ' || title_ar,
         format('Synthetic rental · %s m² · شقة تجريبية للإيجار', sqm),
         'Amman', 'Synthetic unit ' || code, 'rent', rent, 'available'
  from catalog
  on conflict (id) do nothing
  returning id
)
insert into ajerni_internal.listing_discovery
  (property_id, neighborhood, amenities, latitude_e2, longitude_e2, property_type, area_sqm)
select id, district, features, lat, lon, 'apartment', sqm
from catalog join added using (id);
