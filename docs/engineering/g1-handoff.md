# G1 property integration handoff

This increment implements the backend portion of the updated Ajerni handoff. It preserves Flutter's mock UI while giving the mobile team an executable REST contract. Supabase Auth remains the session authority. A trusted operator provisions a lessor profile for each synthetic owner fixture. The backend has no public role-assignment or identity-verification endpoint.

## Client contract

Use the [OpenAPI JSON](../api/openapi.json) and the paths below under `/api/v1`.

| Method and path | Behavior |
| --- | --- |
| `GET /properties` | Anonymous or signed-in browse against the public projection. City filter matches exactly. Default limit 20, maximum 50, optional UUID cursor. |
| `GET /properties/:id` | Public details only for available listings. Invalid UUID is 400. Unknown or unpublished listing is 404. |
| `GET /profiles/me` | Bearer token required. Returns a limited profile and 404 if there is no profile row. No phone or national ID is selected. |
| `POST /properties` | Verified JWT and a current lessor profile, creating a draft owned by the authenticated subject. Body excludes owner, status, and verification flags. |
| `GET /properties/drafts/:id` | Own-draft only. The read does not return the private address field. |
| `PUT /properties/drafts/:id` | Replace details of the caller's own draft. Non-owner and already-published rows return 404. Current UI must collect the required address on replacement. |
| `POST /properties/drafts/:id/publish` | The current profile must be a verified lessor. DB checks ownership and draft status atomically. Returns 204 once, 404 for unavailable draft, 403 for ineligible caller. This check indicates owner account verification, without claiming DLS title verification. |

Draft write money uses decimal strings in JOD, with two fractional digits of storage precision and an optional third zero. Rent, sale and both have different required amounts. Public responses format the amount to three decimals with explicit currency. Use integer fils in Flutter. Keep exact addresses, coordinates, private floor amounts and personal data out of public view. Titles and descriptions are public free text, so review fixture and publication content accordingly.

Errors return an `error` object with `code`, `message`, and `requestId`. Mobile should localize the code and show distinct states for invalid request, expired sign-in, permission denied, missing resource and service unavailable.

## Reproduce the checks

1. From `backend/`, run `npm ci`, `npm run lint`, `npm test -- --runInBand`, `npm run test:e2e -- --runInBand`, and `npm run openapi:export`.
2. For disposable PostgreSQL, apply `supabase/tests/fixture-auth.sql`, then `supabase/schema.sql`, then both entries under `supabase/migrations/` in filename order, then `supabase/tests/g1-listings.sql`. Use `psql -v ON_ERROR_STOP=1` for every script, with the database connection set explicitly to the fixture instance.
3. In a separate Supabase dev project, inventory grants, column privileges, roles, RLS, functions, storage and alternate exposure paths before applying the additive migrations. Use the baseline schema only on a fresh project. Supabase already provides Auth and system roles, so skip `fixture-auth.sql` there.
4. Seed and sign in two lessors and a tenant with synthetic accounts. Enable an asymmetric JWT signing key supported by the guard (ES256 or RS256). Exercise create, edit, publish, anonymous browse and denied access from a second account against the actual Supabase Data API. Confirm anonymous requests cannot read draft records or private columns.
5. Give the schema and fixtures to Awni and Bushra to connect the Flutter repositories. Record G1 acceptance on Android and iOS only after the seeded real-sandbox run.

Local PostgreSQL exercises the privileges and policies with fixture versions of Supabase roles and `auth.uid()`. API tests exercise the Fastify routing, request shape and actual JWT signature processing using synthetic JWKS. They do not cover hosted PostgREST/configuration, OTP, production grants or mobile release builds. No real PII is appropriate for this increment.
