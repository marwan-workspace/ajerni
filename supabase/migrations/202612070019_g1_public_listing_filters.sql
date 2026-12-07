begin;

create index properties_available_city_page_idx on public.properties (city,id)
  where status='available';
create index properties_available_rent_price_idx on public.properties (rental_price_monthly,id)
  where status='available' and listing_purpose in ('rent','both');
create index properties_available_sale_price_idx on public.properties (sale_price,id)
  where status='available' and listing_purpose in ('sale','both');

commit;
