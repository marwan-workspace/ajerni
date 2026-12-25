# GP1 rehearsal on the disposable stack

Use `dev` at or after [PR #84](https://github.com/marwan-workspace/ajerni/pull/84). For V3 use the forward migration history through 070. Confirm the API readiness endpoint before launching. Keep an existing disposable project and its backup separate from other histories. See [the rollout notes](reliability-review.md). Never point these commands at a hosted project. Keep the generated account file and APK on the demonstration machine.

## Prepare the host

Start Docker Desktop with Linux containers. Use Node 24, Flutter 3.41.9, Supabase CLI 3.5.0, the Android SDK and a configured Pixel emulator. In PowerShell from the repository root, the first line selects the local SDKs when installed in the ignored tools directory. On a fresh checkout install the pinned dependencies first with `npm ci --prefix backend` and `flutter pub get --enforce-lockfile`.

```powershell
. ./tool/desktop.ps1
docker version
npm run build --prefix backend
node backend/scripts/local.mjs start
node backend/scripts/local.mjs seed
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership
```

Keep that API terminal open. In a second terminal run the following. Substitute the actual serial reported by adb.

```powershell
. ./tool/desktop.ps1
Invoke-RestMethod http://127.0.0.1:3000/api/v1/health
Invoke-RestMethod http://127.0.0.1:3000/api/v1/health/ready
node tool/verify.mjs demo-android
adb devices
adb -s emulator-5560 install -r build/app/outputs/flutter-apk/app-profile.apk
adb -s emulator-5560 shell am start -W -n com.ajerni.ajerni_app/.MainActivity
```

The Android emulator uses 10.0.2.2 for host ports 3000 and 54321. The Android build generates its local settings from the disposable project. A physical phone needs separate networking configuration. Use [the verifier runbook](local-backend.md#optional-phone-qr-rehearsal-on-a-private-lan) for QR testing.

## Rental search rehearsal

The disposable seed adds 12 bilingual apartments in Jubeiha, Shmeisani, Khalda, Abdoun, Sweifieh and Jabal Amman. Titles start with [Demo]. These examples are fictional. Keep them out of all valuation training sets. Ten examples have approximate pins and two are list-only. Running seed again leaves edits and reservations intact.

With the API running, use `node backend/scripts/check-fixture-rentals.mjs` before using these listings for negotiations. The check expects all 12 to be available and walks several pages. Select furnished rentals in Amman up to 350 JOD to find four examples including one exactly at 350. Parking plus an elevator in Khalda up to 400 JOD returns one example at 375. Other existing listings may also match. The check considers the reserved fixture IDs only.

## Demonstrate with synthetic participants

Use Profile to sign in. Home shares search state with Explore. Use Messages for private conversations and My Rentals for contract terms, activation and tenancy actions. Owner management is available from Home after signing in as the synthetic lessor. Find generated logins in the ignored `.ajerni-local-supabase/gp1-fixture-users.json`. Rerunning seed reuses accounts. Start a fresh rental listing for each full run if the original is already reserved. Sign out between roles.

1. As owner, publish an available rental in Amman. As renter, browse, open it, send a message and offer rent. As owner, counter. As renter, accept that exact offer.
2. Open My Contracts. Propose a revision and compare the rent and dates on both accounts. Approve the same current version. Old approvals cannot carry over.
3. Give simulation consent and confirm a separate code for each account via [local Mailpit](http://127.0.0.1:54324). Save the issued bilingual PDF twice. Compare the file hashes and open its QR destination. Select the original, then a copy with a changed byte. Expect a match and a mismatch respectively.
4. Explicitly activate the issued simulation agreement. Check the active tenancy, a private maintenance photo and a simulated receipt. A renewal proposal must leave its predecessor intact. Check the new version separately before activation.
5. As outsider, confirm no private conversation, agreement, PDF or inspection photo is accessible. As a designated reviewer, check only the permitted queues. Use the second reviewer for an independent appeal.
6. Repeat in Arabic and English. Record the device, OS, build SHA, actor role, step and observed result. Keep codes, private files and screenshots out of Git.

## Verify or recover

Use `node tool/verify.mjs integration` for the connected automated cases. The runner creates separate synthetic fixtures and uses its own API port. Use `node tool/verify.mjs backend mobile database ai` for the independent suites. If Docker is unavailable, verify the Docker engine is running before retrying. If an existing PDF has a loopback QR, use the host browser or the documented adb reverse mapping. Reissuing the same document preserves its original bytes.

Stop the interactive API with Ctrl+C. Use `node backend/scripts/local.mjs stop` only when the disposable stack is no longer needed. Signing, civic checks and payments are simulations.
