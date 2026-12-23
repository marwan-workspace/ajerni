# Simulated identity review

This local, Sanad-style exercise uses fixed synthetic evidence scenarios. It records a request and an auditable review for disposable `@example.test` accounts. It takes no identity number, document, or photo, and approvals leave the actual profile verification status intact.

Use the disposable project and `node backend/scripts/local.mjs api --with-demo-identity`. Run the connected debug app with `--dart-define=AJERNI_DEMO_IDENTITY=true` and open **Simulated identity review** in Account. The backend requires the local loopback Supabase origin, development mode, and an explicit simulation flag. Hosted routes return unavailable.

For a synthetic reviewer in the disposable database only, grant the existing test account the `admin` profile role and add that profile ID to `ajerni_internal.identity_reviewers`. The review queue also requires a confirmed synthetic email and excludes the reviewer's own request. Removing the assignment immediately revokes review access. A review records the selected outcome, assigned reviewer and time. The request status is visible only to the synthetic applicant.
