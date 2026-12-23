# GP1 execution record · 12 December 2026

## Integrated checkpoint

[PR #84](https://github.com/marwan-workspace/ajerni/pull/84) merged into `dev` at [99b7fe4](https://github.com/marwan-workspace/ajerni/commit/99b7fe4401b0eff6c3b5262c8010a028afdf6955). The [post-merge checks](https://github.com/marwan-workspace/ajerni/actions/runs/48976053679) passed. The two earlier drafts were merged with it. See [subsequent checks and migration 053](reliability-review.md).

## Starting state

The Desktop checkout started clean at `1595798`, sixteen commits above dev `326ddfb`. Main remains `92d1f5f`. The work started on `fix/78-gp1-rental-integration` in [draft PR #84](https://github.com/marwan-workspace/ajerni/pull/84). GitHub CLI and Git author matched marwanshashtari. Local starting refs are preserved under ajerni documents/engineering/gp1-start-1595798.txt.

| Commit | Scope and evidence |
| --- | --- |
| cc585ba, bb9e477 | Resolved five document conflicts from #83. Git patch comparison found identity commit 70085e9 equivalent to 09b6529. Preserved #73 ancestry. Both original drafts remained open at this step. |
| 48f1763 | Host browser accepted the issued file, rejected one edited byte and returned 404 for an unknown ID. No PDF upload. Phone verification still needs adb reverse or a trusted verifier-only HTTPS origin. |
| 6dc15f8, 1fd612e | Migrations 051–052 add an explicit simulated activation step, immutable predecessor and renewal revision checks. |
| e84cd31 | Local fictional lookup and bilingual discovery. See [evaluation](gp1-intelligence-evaluation.md). |
| d32740c | [30 architecture views](../architecture/README.md) and [14 schema views](../database/database-overview.md). Two ignored PDF atlases confirmed at 30 and 14 pages. |
| e7e0ff8 | The new widget test reproduced a Future returned by a setState callback. Block callbacks fixed retries in seven screens. Tests cover history and reviewer visibility on account changes. |
| 03aee0d | [Rehearsal setup](gp1-rehearsal.md), five generated synthetic accounts and APK. Two seed runs reused fixtures. |
| b2eb782, 851a3d7 | Scoped analysis and portable exclusions for local tools and private artifacts. |

## Evidence by environment

| Check | Result |
| --- | --- |
| Backend | PASS · lint, build, OpenAPI comparison, 38 unit and 40 HTTP tests. |
| SQL | PASS · isolated replay through 052 with permissions, concurrency and renewal checks. |
| Local integration | PASS · 11 connected cases against Docker, Auth, PostgreSQL, Storage, Mailpit and NestJS through 052. Flutter repositories exercised the journey before the last UI retry fixes. |
| Flutter | PASS · five focused widget tests, then 104 passed with 11 connected cases skipped in ordinary mode and run separately. |
| Analysis | PASS · after b2eb782, lib, test and tool cover all tracked Dart files. 17 informational style findings, zero warnings or errors. Unscoped analysis also scanned an ignored SDK via a Windows short path and failed. |
| Android | PARTIAL · debug APK installed on Pixel_7, Android 17 API 37. Cold startup timed out with launcher and System UI delays. After waiting, the activity resumed, health returned 200 from the emulator and Search retried a failed first load successfully. Synthetic listings appeared and English input suggested Amman. Filtered results changed. After slow keyboard input truncated the first phrase, entering “under 400 JOD” in smaller chunks populated the editable maximum of 400 and retained Amman. Search returned visible monthly rents of 350.000 and 350.250 JOD. Boundary equality was not tested on device. Full mobile rental journey pending. |
| AI fixtures | PASS · eight offline tests. Filter extraction improved from 85 to 100 exact matches on 100 known synthetic examples. Five photo pairs showed both a false positive and a missed reuse. No market or legal validation. |
| Hosted at initial rehearsal | BLOCKED · [backend job](https://github.com/marwan-workspace/ajerni/actions/runs/48970440656/job/150619780670) did not start. The organization payment or spending-limit gate persisted after the plan update. Local PR metadata check passed. |
| Physical devices and staging | PENDING · no physical device, staging restore, live civic, real signature or payment acceptance. |

### Hosted recovery on 12 December

After the visibility change, the [integration checks](https://github.com/marwan-workspace/ajerni/actions/runs/48971882159), [metadata](https://github.com/marwan-workspace/ajerni/actions/runs/48971882011) and [push checks](https://github.com/marwan-workspace/ajerni/actions/runs/48971878724) passed for dad6490. Commit 0bbbdf0 disables shared mock staff access by default and passed 106 ordinary Flutter tests plus the focused debug configuration checks. The installer pin in 0193624 keeps the existing CLI version. Verify the latest head separately. See [visibility guidance](../security/repository-visibility.md).

### Connected journey

- Passed through the API or connected Dart repositories — account access and recovery, publication, public discovery, private messaging and repeat-safe sends, counteroffer, acceptance, revision, exact review, stale rejection, both simulation codes, protected PDF, retry and unrelated account denials.
- Passed in the disposable environment — explicit simulation activation, private tenancy operations, photo and simulated ledger checks. Some checks use distinct fixtures. A single uninterrupted mobile journey from new listing through renewal remains open.
- The host browser file comparison and earlier Android native save are separate observations. Keep the existing PDF unchanged.

### Next assignments

1. Marwan verifies follow-up PR checks and keeps promotion to main separate. Preserve tag targets and billing settings.
2. Awni rehearses the full mobile flow in both languages, then records device and OS details for picker, recovery, native save, QR and accessibility.
3. Bushra repeats outsider and reviewer boundaries, evaluates unseen bilingual search and labels realistic photo examples. Require a versioned, approved Jordanian corpus and expert questions before real legal retrieval.
4. Rehearse staging backups, private media restore and retention after authorization. No cross-tenancy sharing or live integrations.

For the graduation report use the [scope](project-requirements.md), [traceability](../requirements/traceability.md), [design](current-architecture.md), implementation commits above and the evaluation limits by environment. The [handoff](../../AJERNI_HANDOFF.md) lists the earlier history.
