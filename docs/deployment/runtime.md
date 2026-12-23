# Runtime boundaries and deployment preflight

Use explicit NODE_ENV. Development enables interactive API documentation. Test, staging and production do not. The local runner injects development settings for the loopback project. Hosted startup rejects local switches and simulation origins. Both hosted keys must be present and match their expected roles. The legacy JWT payload check catches configuration mistakes only. Supabase performs authentication and the server guard independently verifies user tokens with JWKS. No credential belongs in logs or client builds.

| Boundary | Threat | Control and acceptance |
| --- | --- | --- |
| Device to API | Lost session or account change exposes prior activity | Bind actions to the current session, deny invalid issuer, audience, role and expiry. Test recovery, logout, stale requests and outsider access. |
| API to PostgreSQL | Privileged client used for ordinary reads | Use the public client for public projections and caller JWT for participant access. Verify SQL policy fixtures and staff reassignment after restore. |
| Upload to gallery | Raw image or address becomes public | Serve processed media only, authorize every read, test revoked visibility. Check retention and orphan cleanup on staging. |
| Agreement to document | Wrong revision or repeated issuance | Require exact-version approval and separate simulated consent. Re-read identical bytes, reject changed bytes, deny unrelated users. |
| Source or model to user | Private input or unsupported prediction | Keep prompts local, use approved public material only for optional ranking and abstain on missing evidence. Require separate human review. |
| Build to deployment | Local flags or credentials reach hosted runtime | Inject secrets at runtime. Test invalid starts, inspect the release artifact, restrict ingress to approved TLS and keep a last-known-good image. |

For hosted rehearsal provision isolated storage, mail, keys and database. Set NODE_ENV to staging, supply SUPABASE_URL as an HTTPS origin, SUPABASE_ANON_KEY as a publishable or legacy anon credential and SUPABASE_SERVICE_ROLE_KEY as a distinct server secret. Set PORT explicitly. Never copy a development environment file. Confirm that a bad origin, swapped roles, missing key or enabled local simulation prevents startup. Confirm API docs are inaccessible. Check liveness and a real read separately. A passing process check cannot establish storage, email or database health.

Before rollout, restore a backup into an isolated target and verify both SQL permissions and private media. Exercise denied reads, reminder retries, cleanup and simulated flows on disposable infrastructure only. Record actual restoration time, data loss window, operator and incident contact. Do not roll a schema backward across new precision. Pause affected writes and use a reviewed forward repair. Retention, recovery objectives, staging evidence and release approval remain outstanding.
