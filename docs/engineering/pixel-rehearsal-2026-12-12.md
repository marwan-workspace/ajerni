# GP1 rehearsal on the Pixel 7 emulator

12 December 2026 · Android 17, API 37 · synthetic local fixtures

[The earlier integration](https://github.com/marwan-workspace/ajerni/pull/84) merged into dev at `99b7fe4`. The emulator used the connected debug builds from [734fb6b](https://github.com/marwan-workspace/ajerni/commit/734fb6b96b62bdb2c566dc77eaf7e7c70675d0bc) and [4712c37](https://github.com/marwan-workspace/ajerni/commit/4712c37790beb27ed4203c5f27d0432147faa2e7) in [#85](https://github.com/marwan-workspace/ajerni/pull/85). The API used the disposable Supabase project through migration 053. No hosted database, live identity, civic service, funds or legal signature participated.

## What the mobile screens established

| Step | Observation |
| --- | --- |
| Discovery | English and Arabic browsing worked. Arabic listing details opened. The first cold launch exceeded the adb wait before the activity rendered. |
| Owner and renter | The owner published a listing at 378.500 JOD. The renter found it without its private street address and offered 360.500 JOD. The owner countered at 365.250 JOD. |
| Account changes | The first build retained the previous email at sign-out. After installing 4712c37 over it, the account fields cleared between participants. This was a two-build rehearsal. |
| Agreement | The renter accepted offer revision 2. The draft opened at 365.250 JOD. A revision changed the rent to 363.250 JOD. Both participants reviewed and approved version 2. |
| Simulated signing | Separate Mailpit challenges completed on both accounts. An early resend displayed a cooldown. An initial automation attempt missed the input field. The correct field accepted the code. |
| Native save | Android saved the two-page agreement twice to Downloads. Both files were 168,228 bytes with the same SHA-256. The exported copies stay on the device after sign-out. Use synthetic data on shared hardware. |
| Simulated identity | The renter requested a review. Assigned staff approved the matching example and the renter saw the recorded result. The actual verification flag stayed false. |
| Simulated ownership | The owner submitted a matching example for the same listing. Assigned staff approved it. The owner saw the result and the property stayed reserved. |
| Staff controls | The reviewer saw one case per queue before deciding and zero afterwards. False Listings Detection opened with no matching signals. No live moderation action was taken. |

## Independent API and browser checks

After a session interruption, the local API was unavailable. Starting it again restored health 200. Both participants retrieved the same issued bytes with no-store caching. An unrelated account received 404 for the agreement, reviews and PDF. A request without a session received 401 for the PDF. The staff queues returned 403 for an unrelated user and for a separate admin assigned to appeals. Two non-owners received 404 for the ownership request. Assigned review access remained distinct from a general admin role.

The host decoded the QR embedded in the downloaded file. A browser at its loopback verifier accepted the original and rejected a one-byte change. There was no PDF upload. An unknown document returned 404. A physical camera scan remains open.

The rental starts on 22 December 2026. This run stopped before simulated activation. The [connected fixtures](../../test/local_connected_smoke_test.dart) cover activation and post-agreement behavior independently. No dates were changed to bypass a guard.

## Review screen regression

The application and staff screens displayed a contract-specific refresh action. A widget regression also showed an old approval beside an unavailable result after a denied read. The follow-up clears the old status and queue on refresh. The applicant can retry without submitting another case. Tests cover a 404 followed by recovery, assignment loss, decline-only incomplete evidence and Arabic right-to-left controls.

- [Application and staff tests](https://github.com/marwan-workspace/ajerni/blob/44083915529d/test/simulated_verification_test.dart)
- [Listing moderation tests](https://github.com/marwan-workspace/ajerni/blob/f0081ccd8213/test/listing_moderation_test.dart)
- [Identity permissions](../../supabase/tests/g3-simulated-identity-review.sql) and [ownership permissions](../../supabase/tests/g3-simulated-ownership-review.sql)
- [Demo setup](gp1-rehearsal.md) and [staging requirements](../deployment/README.md)

## Remaining acceptance

Marwan verifies the reviewed merge heads and rehearses recovery before a separate release PR. Awni repeats the journey on authorized physical devices, including file handling, large text, photo selection and a real camera scan. Bushra validates role changes, appeal independence and tenancy boundaries, and records evidence with the build ID. No real personal documents or passwords belong in the evidence.
