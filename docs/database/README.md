# Database changes

Apply the [baseline schema](../../supabase/schema.sql) followed by the sorted [migrations](../../supabase/migrations/). Install scheduled operations in the approved environment using the [operation files](../../supabase/operations/). For exact versions included here, see the [migration index](migration-index.md).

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
