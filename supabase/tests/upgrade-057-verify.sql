begin;
select 'ajerni_disposable_fixture'::regnamespace;
do $$
declare
  listing constant uuid := '05700000-0000-4000-8000-000000000003';
begin
  if not exists (
    select 1 from public.properties p join public.contracts c on c.property_id = p.id
    where p.id = listing and p.rental_price_monthly = 350.250 and p.sale_price = 999999999999.990
      and p.security_deposit = 375.010 and c.monthly_rent = 350.250 and c.total_agreed_price = 4203.000
  ) then raise exception 'Legacy JOD amount changed'; end if;
  update public.properties set rental_price_monthly = 350.251,
    security_deposit = 0.001, sale_price = 999999999999.999 where id = listing;
  if not exists (select 1 from public.properties where id = listing
      and rental_price_monthly = 350.251 and sale_price = 999999999999.999 and security_deposit = 0.001)
  then raise exception 'Listing lost fils'; end if;
  begin
    update public.properties set rental_price_monthly = 350.2511 where id = listing;
    raise exception 'Sub-fils direct write silently rounded';
  exception when check_violation then null;
  end;
  begin
    update public.properties set sale_price = 1000000000000 where id = listing;
    raise exception 'Sale price exceeded supported integral range';
  exception when check_violation then null;
  end;
end;
$$;

-- Remove only the records seeded by upgrade-057-seed on the disposable cluster.
delete from public.contracts where id = '05700000-0000-4000-8000-000000000004';
delete from public.properties where id = '05700000-0000-4000-8000-000000000003';
delete from auth.users where id in ('05700000-0000-4000-8000-000000000001','05700000-0000-4000-8000-000000000002');
commit;
