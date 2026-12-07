# Connected Flutter discovery

Set `AJERNI_API_BASE_URL` at build time to enter the connected guest experience in Flutter. It provides public list and detail, city and purpose filtering, inclusive JOD price bounds, pagination and Arabic and English error states. Listing prices retain the API's exact decimal text. This view omits prototype photos and private listing fields.

```shell
flutter run --dart-define=AJERNI_API_BASE_URL=http://10.0.2.2:3000/api/v1
```

Use `127.0.0.1` for local desktop or the iOS simulator. The Android emulator targets the host through `10.0.2.2`. Plain HTTP is limited to local debug hosts. Release configuration uses HTTPS. Start the local API from the development runbook before launching the app.

An unconfigured app retains the existing prototype flow for fixture tests and design review. Connected guest browse uses a separate public projection. Widget and transport tests cover listing selection, private fields, exact JOD values and development URL restrictions.

## Connect an account

Start the [local backend stack](local-backend.md), create a confirmed synthetic email/password account in the local Supabase Auth dashboard, and copy the local project's publishable or anon key. With the local API already running, use these additional build defines for an Android emulator:

```shell
flutter run --dart-define=AJERNI_API_BASE_URL=http://10.0.2.2:3000/api/v1 --dart-define=AJERNI_AUTH_URL=http://10.0.2.2:54321 --dart-define=AJERNI_SUPABASE_PUBLIC_KEY=<local-public-key>
```

Use the project origin for `AJERNI_AUTH_URL`. It has no `/auth/v1` suffix. Use only a Supabase publishable or legacy anon key in the mobile build. From **Account**, sign in with the synthetic credentials, initialize a missing profile, save an available listing from its details, then list or remove favorites from **Saved listings**. With the Auth defines omitted, the app starts in connected guest mode.

Email credentials are sent to the configured Supabase Auth origin. Only the user access token goes to the configured NestJS API. Tokens stay in memory, with one shared refresh for simultaneous requests. Closing the app clears the session. Signing out discards local tokens immediately and requests revocation for the current session when the Auth service is reachable. Saves and removals follow the server's idempotent API contract. The UI does not cache private favorites across accounts.

Transport and widget tests cover profile provisioning, authentication headers, refresh overlap and sign-out during refresh. Physical device acceptance, signup, recovery, phone verification, and secure session persistence remain follow-up work.

## Repeat the integrated check

With the local containers running and both the NestJS build and Flutter dependencies installed, run `node backend/scripts/local.mjs smoke --with-mobile` from the project root. The runner starts a loopback-only API, creates two confirmed synthetic users and one shared public listing, passes fixture access to the Flutter repositories in a child process, and removes the fixtures at the end. It verifies empty initial profiles, profile creation and replay, exact JOD values, account-isolated favorites, repeated saves and removals, and the signed-out state. GitHub runs this check against disposable containers. Use the standard smoke command without the flag for backend-only checks.
