-- Apply as the database maintainer in an approved environment.
create extension if not exists pg_cron;
select cron.schedule(
  'ajerni-lease-expiry-reminders',
  '15 * * * *',
  'select public.dispatch_lease_expiry_reminders(100);'
);
