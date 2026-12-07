# In-app viewing reminders

This increment covers the viewing portion of **FR-09** and **FR-26**. Both participants receive one `viewing_reminder` inbox item per confirmed appointment. I used a one-hour eligibility window and a one-minute schedule because the V2 specification calls for reminders and leaves the exact timing open. The database compares timestamp instants regardless of the viewing’s original offset.

## Security and state

| Boundary | Behavior and check |
| --- | --- |
| Dispatch | The PostgREST function is executable by the trusted service role. Anonymous and authenticated mobile roles cannot use it or read/write the internal marker. There is no new mobile request to trigger dispatch. |
| Inbox | The reminder references the viewing ID. It carries no message, address, email or phone. The existing recipient policy decides who can see it, and the existing acknowledgement endpoint handles read state. |
| Eligibility | A viewing must be confirmed and start in the future within one hour. Earlier, later, requested, declined and cancelled records are skipped. A viewing confirmed inside the window becomes eligible on the next run. |
| Retry and concurrency | A worker locks up to 100 eligible appointments and skips rows already locked by cancellation or another worker. The sent marker and inbox inserts commit together. Each appointment and recipient pair also has a unique event key. If cancellation commits before dispatch, no reminder is created. If dispatch commits first, the later cancellation appears as its own inbox event. |

## Run and verify

On a disposable local stack, run `node backend/scripts/local.mjs reminders` to run one batch. It uses the generated local service credential and reports the number of notices created. The full-stack smoke check includes a real confirmed appointment, two simultaneous PostgREST dispatch calls, the denied user-role RPC and delivery to both participants. Run it on a fresh database when other due appointments could affect the batch totals.

For scheduled environments, apply the feature migration and then run `supabase/operations/schedule-viewing-reminders.sql` as the database maintainer. Confirm the named job is active, verify successful runs in `cron.job_run_details`, and remove it with `select cron.unschedule('ajerni-viewing-reminders');` if dispatch must be paused. Keep the rollout with the environment owner. [Supabase Cron quickstart](https://supabase.com/docs/guides/cron/quickstart)

Awni can route the new inbox kind to the viewing detail and load its current status for display. Bushra can verify reminder and cancellation copy in both languages. Push delivery, reminder preferences, and contract or payment reminders remain future increments.
