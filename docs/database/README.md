# Database changes

Apply the [baseline schema](../../supabase/schema.sql) followed by the sorted [migrations](../../supabase/migrations/). The audit has 46 migrations on `dev`. Migration 047 belongs to draft #73. Install scheduled operations in the approved environment using the [operation files](../../supabase/operations/).

Use synthetic accounts for local fixtures. A change to policies, privileges, transactions, or storage needs positive and negative role cases. Test retries and concurrency when duplicate processing would change behavior. For applied migrations, follow up with a new migration and document the forward recovery path. See [migration verification](../testing/README.md#postgresql) and [deployment](../deployment/README.md).
