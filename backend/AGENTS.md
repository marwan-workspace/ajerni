# Ajerni backend engineering rules

Follow [the repository rules](../AGENTS.md). This backend uses NestJS with Fastify, DTO validation, a common API error envelope, and a generated OpenAPI contract. Use the helpers already in `src/http` and the existing module boundaries.

Use a Supabase client with the current caller's token for authorized user operations. Document any privileged client, enforce authorization before invoking it, and cover unauthenticated, unauthorized, tenant-crossing and replay cases where applicable. Use the migration ordering and fixture guidance in [database documentation](../docs/database/README.md).

Run the backend build, lint, and targeted tests before requesting review. Refresh OpenAPI when routes or DTOs change. The [testing guide](../docs/testing/README.md) lists exact commands and the disposable-stack checks.
