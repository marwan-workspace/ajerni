# Concurrent offer and viewing state audit

The PostgreSQL fixture runner now adds two different-session tests after migration replay. This complements the existing sequential fixture checks. Both tests observe the losing session blocked on the winning session in `pg_stat_activity` before releasing the winning transaction, so merely running two requests in sequence cannot pass.

| Race | Expected and observed result on PostgreSQL 18 |
| --- | --- |
| One owner accepts two offers on the same available property | The second transaction waits on the first. After the first commits, the second fails with the negotiation conflict. Exactly one offer has an accepted revision and the property is reserved. |
| One owner confirms two appointments with overlapping time ranges | The second transaction waits on PostgreSQL's exclusion constraint and fails with an exclusion violation after the first commits. Exactly one is confirmed, and the other remains requested. |

Run the existing `supabase/tests/Test-LocalMigrations.ps1` with the local PostgreSQL bin directory. The new race runner requires the test-only marker created by `fixture-auth.sql`, and local mode accepts only the loopback fixture connection. CI uses the disposable PostgreSQL service. Synthetic fixtures and commands do not contact hosted Supabase.

These checks verify database transactions and the observed SQL errors. Repeat permission and conflict behavior through the isolated Supabase API before rollout.
