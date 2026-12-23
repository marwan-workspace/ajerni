# Database changes

## Migration 069 · rental records (#79)

Use the ordered migration runner through 202612230069. Back up the database
and private objects before an upgrade. Schedule a maintenance window for the
table locks and deploy the API together with the migration. Earlier API builds
embed the previous review-copy relation and cannot query the renamed table.
The updated server accepts previous mobile paths and already-issued QR links.

The public review snapshot is now `public.contract_review_copies`. The eight
private relations in `ajerni_internal` are `agreement_documents`,
`identity_cases`, `identity_reviewers`, `ownership_cases`, `ownership_reviewers`,
`signature_events`, `signing_challenges` and `tenancy_activations`.
The migration retains the rows, relation identity, grants and policies. It
refreshes application function definitions that store relation names in text.
Run as the application migration owner. If another owner has dependent
functions or the lock times out, the transaction fails. Investigate before retrying.

Run `node tool/verify.mjs database` on disposable PostgreSQL. The 069 fixtures
compare all nine relation identifiers, access lists, RLS flags and policy counts
before and after the rename. On the local stack, regenerate the catalogue with
`node docs/database/generate.mjs`, then run connected verification. Check that
participants can retrieve an existing agreement and outsiders remain denied.

On a failed transaction, keep the previous API and confirm the previous table
names remain. After a committed upgrade, prefer a corrective forward migration.
If recovery requires the backup, restore to an isolated database, reconcile
post-backup writes, verify participant access and PDF digests, and switch the
matching API and database together. Do not overwrite the live database.

## Private profile and owner covers (#75, #76)

Apply 067 and 068 before deploying the API. Existing profiles start with a null city.
The regular profile response stays unchanged. GET and PUT `/api/v1/profiles/me/details`
use the signed-in account only. Both mobile and city are optional personal data.
An empty string clears the field. A mobile is a contact preference, never an
authentication method, identity check or grant of access. Avoid logging these bodies.
The new owner RPC uses the paged ownership check and the owner photo list.
Only the first photo ID accompanies a listing. Its bytes still require authorization.

Replay with `node tool/verify.mjs database` including the rollback-only
`g1-private-profile-details.sql` checks. In disposable local integration, confirm
a private cover is readable only by its owner and profile edits remain isolated.
For recovery restore the prior API and app together, retaining the additive column
and functions. Preserve saved data and use a forward migration for corrections.


Apply the [baseline schema](../../supabase/schema.sql) followed by the sorted [migrations](../../supabase/migrations/). Install scheduled operations in the approved environment using the [operation files](../../supabase/operations/). For exact versions included here, see the [migration index](migration-index.md).

## Owner editing and reminders (#76)

Apply 062–066 in order after 061 before releasing the new API. The generated catalogue now includes 062 through 066. Migrations 062 and 063 return eligible owner listings to private draft status. Migration 064 defaults existing profiles to payment reminders enabled. Migration 065 creates an inbox notice when a simulated rent charge is created. This does not dispatch payments. Migration 066 restores the older two-argument preference RPC and preserves the third setting atomically when an older client saves preferences.

Schedule the sequence as one maintenance window because 064 temporarily removes the old function signature. Back up before rollout. Verify with the owned listing lifecycle, inbox preferences and simulated rent ledger fixtures in a disposable database. Check both signatures via `to_regprocedure('public.set_my_notification_preferences(boolean,boolean)')` and `to_regprocedure('public.set_my_notification_preferences(boolean,boolean,boolean)')` after deployment. On failure hold traffic, retain preference rows and listings, and complete the sequence or roll forward with a corrective migration. Verify backups separately before any approved restore.

## Find a record

- Start with the [presentation ERD](presentation-erd.mmd) for a simplified view of the selected rental relationships. This deliberately omits secondary references, keys and schema names. The private PDF entity is in `ajerni_internal`.
- Use the [model index](database-overview.md) to choose a module, [core keys](core-erd.mmd) or [all application keys](complete-erd.mmd). For full-scale viewing, use the corresponding SVG. Each separate domain diagram contains the SQL fields for its tables and direct parents.
- Consult the [data dictionary](data-dictionary.md) for types, defaults, nullability, constraints and indexes. Classification is a conservative documentation aid, not an access decision.
- Inspect [grants, policies and function access](rls-policy-matrix.md) alongside the SQL routines before drawing access conclusions. See [the architecture atlas](../architecture/README.md) for the associated workflows.

The [administrative](administration-erd.mmd), [rental management](rental-management-erd.mmd) and [intelligence](intelligence-erd.mmd) views overlap module diagrams. Isolated intelligence tables deliberately have no invented relationship to a user. Offline training rows and search parsing do not live in these tables.

## Rebuild from local metadata

From the repository root, use the disposable stack described in [local setup](../engineering/local-backend.md). Run `node docs/database/generate.mjs`. The [catalogue query](catalog.sql) runs in a read-only repeatable-read transaction against `supabase_db_ajerni-local`. It reads system metadata and migration version numbers only. Generation refuses a mismatch between the applied sequence and repository migration IDs. The optional `--applied-only` flag documents an older prefix before an upgrade. Compare the ledger and SQL files separately when investigating drift. A matching version number cannot prove the deployed file was identical.

The generator replaces the catalogue, migration index and 16 derived diagrams. Review the handwritten presentation ERD, architecture sources and table purposes when the schema changes. Include only application-owned objects in the dictionary. Storage policies and Auth key references are included for context.

## Render SVG and PDF copies

With Node, backend dependencies and an installed Chromium-family browser, run the following from the repository root. The renderer uses a temporary headless profile and renders the diagrams offline. Set `AJERNI_DIAGRAM_BROWSER` to the installed executable if Brave is unavailable at the default Windows path.

```powershell
npm install --no-audit --no-fund --ignore-scripts --prefix .ajerni-tools/erd mermaid@11.17.2 puppeteer-core@24.43.1
node docs/database/render.mjs
```

Set the environment variable `AJERNI_V3_ATLAS=1` to write to the private V3 report directory and preserve prior atlases. Pass `database` or `architecture` to render one group. Each Mermaid source is parsed before rendering. The script checks the page count of each PDF and saves individual SVG/PDF files and two combined atlases under `ajerni documents/11 - Diagrams/`. The complete graph uses a large vector canvas. Use the smaller module views for print and presentation.

## Verification and recovery

Use synthetic accounts for local fixtures. A change to policies, privileges, transactions, or storage needs positive and negative role cases. Test retries and concurrency when duplicate processing would change behavior. For applied migrations, follow up with a new migration and document the forward recovery path. See [migration verification](../testing/README.md#postgresql) and [deployment](../deployment/README.md).
