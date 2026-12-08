# Lease expiry reminders

The private inbox links a lease expiry notice to the original agreement. The database sends one notice to each participant per end date for active rentals that have started and end within the next seven days, including today in Jordan. Open-ended, terminated, future, expired, and sale agreements are excluded. A changed end date can generate a new notice when it enters the window. The private delivery record survives inbox changes and prevents a previously notified date from being sent again.

The dispatcher locks eligible contracts while it records and inserts both private notices in one transaction. It never changes agreement terms. The existing inbox returns the agreement identifier under recipient RLS and Flutter opens My Contracts using the participant session. Previously issued notices remain in the inbox and the agreement view shows current dates.

For approved environments, install `supabase/operations/schedule-lease-expiry-reminders.sql` after migration 044. It installs an hourly named job. Reapplying it updates the schedule. Use `select cron.unschedule('ajerni-lease-expiry-reminders');` to stop dispatch while retaining the delivery records. The disposable runner's `reminders` command runs both reminder dispatchers. Use synthetic tenants and dates when rehearsing.
