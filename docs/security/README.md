# Security boundaries

The authenticated API validates Supabase JWTs and uses a caller-scoped client for ordinary private data access. Policies, explicit grants and transactional functions protect identity, documents, and participant state. A service-role client remains server-side with an explicit purpose. Test guest, tenant, lessor, participant, assigned reviewer and unrelated actor outcomes where applicable.

Use synthetic evidence in CI and protect signed copies, exact locations and private photos. Capture retention and consent decisions, expiry, disclosure, data rights and access review before release. The [database guide](../database/README.md), [risk register](../governance/audit.md#risks-and-next-action), and [reporting policy](../../SECURITY.md) cover follow-up.

See [visibility changes and external PRs](repository-visibility.md) for the preflight and review process. The offline mock admin screens require a debug build with a nonblank synthetic `AJERNI_MOCK_ADMIN_PASSWORD` compile-time value. Never use real credentials. Connected staff access depends on server-side assignments.
