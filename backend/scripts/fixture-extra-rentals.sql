-- A separate namespace keeps the original 12 search benchmarks unchanged.
with homes(n, district, title, sqm, beds, baths, rent, features, lat, lon) as (
 values
 (1, 'Jubeiha', 'Bright study nook · زاوية دراسة مضيئة', 78, 1, 1, 295, array['furnished','balcony'], 3202, 3592),
 (2, 'Shmeisani', 'Quiet family flat · شقة عائلية هادئة', 125, 2, 2, 445, array['parking','elevator'], 3198, 3588),
 (3, 'Khalda', 'Three bedrooms with a balcony · ثلاث غرف نوم مع شرفة', 175, 3, 2, 565, array['parking','elevator','balcony'], 3200, 3582),
 (4, 'Abdoun', 'Garden level home · شقة بطابق الحديقة', 190, 3, 3, 810, array['parking','furnished'], 3194, 3586),
 (5, 'Sweifieh', 'Furnished city retreat · شقة مفروشة في قلب المدينة', 96, 2, 1, 395, array['furnished','air_conditioning'], 3196, 3584),
 (6, 'Jabal Amman', 'Terrace above the old town · تراس مطل على البلد القديم', 108, 2, 2, 460, array['balcony','air_conditioning'], 3196, 3594)
), catalog as (
 select ('00dd7601-4452-4000-8000-' || lpad(n::text,12,'0'))::uuid as id, homes.* from homes
), added as (
 insert into public.properties
   (id, owner_id, title, description, city, address_line, listing_purpose, rental_price_monthly, status)
 select id, current_setting('ajerni.fixture_owner')::uuid, title,
        format('Synthetic rental · %s m² · شقة تجريبية للإيجار', sqm),
        'Amman', 'Synthetic extension ' || n, 'rent', rent, 'available'
 from catalog on conflict (id) do nothing returning id
)
insert into ajerni_internal.listing_discovery
 (property_id, neighborhood, amenities, latitude_e2, longitude_e2, property_type, area_sqm, bedrooms, bathrooms)
select id, district, features, lat, lon, 'apartment', sqm, beds, baths
from catalog join added using (id);
