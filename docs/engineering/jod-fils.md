# Exact JOD storage and rollout

Migration [057](../../supabase/migrations/202612170057_jod_fils_precision.sql) applies after 056. It covers FR-05, FR-07, FR-08, FR-13, FR-14, FR-20, FR-23 and FR-28. Deposits in the simulated ledger continue to use integer fils.

## Compatibility

Amounts use decimal strings at the HTTP boundary. The integer limit remains ten digits for rent and twelve for sale. The new format accepts up to three fractional digits. Offers, agreement revisions and renewals require a positive amount. PostgreSQL uses exact numeric values with scale and range checks. Checking the unrounded value rejects sub-fils input even for direct writes. Two-decimal amounts keep their value. Existing review snapshots, hashes and issued documents stay unchanged. New frozen terms and renewal responses use three decimal places.

## Rollout and recovery

1. Rehearse on an isolated copy with synthetic rows. Confirm the migration ledger ends at 056, check existing constraints, confirm a restorable backup, and compare aggregate amounts and counts before and after.
2. Quiesce writers and old API workers. Apply 057 as one transaction through the approved migration runner. It takes exclusive table locks and validates constraints against existing rows. The five-second lock timeout aborts a blocked transaction. Investigate contention before retrying.
3. Deploy the updated API and clients before reopening writes. An old API can round new prices and old clients reject three-place inputs. Recheck role boundaries, one-fils offers, approval snapshots and simulated receipts.
4. On validation failure the migration rolls back. After commit, suspend writes and correct with a forward migration. Narrowing the columns or restoring an older API can lose fils. Restore backups only to a separate authorized environment, reconcile intervening writes and validate before any separately approved cutover.

## Public price filters after 058

[Migration 059](../../supabase/migrations/202612170059_discovery_fils_bounds.sql) aligns the inclusive lower and upper search bounds with the twelve-digit sale limit and three-place scale. The original discovery function rejected the final nine fils of the supported range. Direct RPC requests could also express fractions of a fils.

Apply 059 in sequence after 058 and before exposing the updated search endpoint. It replaces the function in one transaction. Tables, rows, result columns, grants and visibility checks stay unchanged. If installation fails, let the transaction roll back and inspect the migration sequence. If a defect appears after commit, deploy a corrected forward replacement preserving the same signature and permission checks.

The [guest regression](../../supabase/tests/g6-jod-filter-bounds.sql) failed on 058 at 999999999999.999 JOD. The full disposable database replay through 059 passed on 17 December 2026. Both public RPCs are covered, including the minimum one-fils price, the maximum price, an over-budget listing, negative bounds, overflow and four fractional places.

## Verification

Run `node tool/verify.mjs database`. The disposable runner seeds two-decimal listings and a contract on 056. After upgrade it checks preserved values, the maximum sale amount, one-fils precision and rejection of four-place writes. Other fixtures exercise private saved searches, offers, version approvals, tenant activation, rent charges, renewals and retries.

For an authorized metadata-only check, expect ten validated range and scale constraints in addition to the two saved-search price constraints.

```sql
select n.nspname, c.relname, k.conname, k.convalidated,
       pg_get_constraintdef(k.oid)
from pg_constraint k
join pg_class c on c.oid = k.conrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname in ('public','ajerni_internal')
  and (k.conname like '%_fils' or k.conname in
       ('saved_searches_min_price_jod_check','saved_searches_max_price_jod_check'))
order by 1,2,3;
```

Local verification on 17 December 2026 passed PostgreSQL 18 migration replay including the seeded upgrade, ten Jest formatter checks, 46 HTTP checks and three focused Flutter tests. This evidence covers disposable fixtures and local code. Staging recovery, physical-device and production acceptance remain open.
