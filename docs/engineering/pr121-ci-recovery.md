# Frontend port CI recovery

PR #121 was inspected at `18efc7c`. Its target was changed from `main` to `dev` and it was marked draft to preserve the development/release workflow while parity is reviewed. The original contributor branch and commits are preserved.

## Reproduced CI causes

- The PR title is required to use Conventional Commits. Its source branch `feat/porting-progress` does not meet the issue-linked branch convention. The PR body also needs one standalone `Tracking issue #76` line. A compliant recovery branch is `fix/76-pr121-ci-recovery`.
- Flutter CI uses the pinned 3.41.9 SDK. Its dependency solver requires `matcher` 0.12.19 and `test_api` 0.7.10. The incoming lockfile recorded 0.12.18 and 0.7.9. Regenerate with the pinned SDK and retain lockfile enforcement.
- Backend unit and HTTP tests passed in the original hosted run. The backend job then failed `openapi:check` because the unpublish endpoint was absent from the generated contract. Regenerate the OpenAPI file and endpoint inventory together.

## Merge acceptance remains open

The incoming diff against `dev` deletes 56 test files and 63 files under `lib/src`. `MARWAN_FEATURES.md` explicitly records unported or mock-only viewings, offers, agreements/signing, renewals, tenancy operations, moderation and other previously connected features. Passing the reduced standard suite cannot establish parity with the existing connected application.

The local connected runner still targets `test/local_connected_smoke_test.dart`, which is deleted by the incoming branch. Restore the connected test and its required implementations while integrating the new design. Preserve legitimate regression assertions. Re-run the complete relevant checks through their documented entry points before declaring the port merge-ready.

No test suppression, CI bypass, branch deletion, main promotion or functional-parity acceptance is part of this recovery increment. Preserve the private local fixture configuration and historical evidence separately from the new port.

## Recovery verification

- Pinned Flutter dependency restore with `--enforce-lockfile` passed after regenerating the two test-library lock entries.
- `node tool/verify.mjs backend` passed locally, including lint, 201 unit cases, 65 HTTP cases, backend build, OpenAPI comparison and endpoint inventory. The new inventory contains 134 operations across 107 paths.
- `flutter test --no-pub --reporter expanded` passed all 24 incoming cases. This count reflects the reduced incoming suite and does not replace the deleted connected regressions.
- The Windows `flutter analyze --no-pub --no-fatal-infos lib test tool` run stalled without diagnostics and its isolated analyzer processes were terminated after approximately 120 seconds. No passing analyzer claim is made.
- `git diff --check` passed. Hosted checks on a recovery commit and the restored connected integration suite remain outstanding.
