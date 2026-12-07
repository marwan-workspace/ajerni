-- Run as the database maintainer on an approved Supabase environment.
-- The named job can be applied again to update its schedule without duplicating it.
create extension if not exists pg_cron;
select cron.schedule(
  'ajerni-viewing-reminders',
  '* * * * *',
  'select public.dispatch_viewing_reminders(100);'
);
