# Changelog

## Unreleased

The rental copilot reuses a validated source ranking for the same topic and focus instead of calling the provider again. The staff look-alike photo check compares small averages first and decodes photos in parallel, with the same matches as before, and a full cache no longer drops photos the current check still needs.

25 December 2026 · [#149](https://github.com/marwan-workspace/ajerni/pull/149): sale estimates with a likely range, area rents that respond to home details, look-alike photo flags, and minimum and maximum filters. Homes for sale were removed from browsing. The map uses OpenStreetMap and needs no key. The demo build is now a profile build, which opens faster; release builds still refuse simulated signing and local HTTP. Unused desktop and web directories, the starter ZIP and two unused images were removed.

Connected signup adds an Arabic and English test-data acknowledgment. Password recovery clears a spent code after an unsuccessful update and offers a safe next step when the response is lost. Both protected branches now allow solo merges through the five existing checks. [PR #96](https://github.com/marwan-workspace/ajerni/pull/96) integrated the dependency fixes into `main`.

The [acceptance follow-up](docs/engineering/gp1-acceptance-2026-12-13.md) adds local database restore checks, connected retry and alert coverage, stricter payment-date routing in the rental information pilot and deterministic rejection of conflicting rental observations. These changes require no new migration.

Development checkpoint · 13 December 2026 · [#93](https://github.com/marwan-workspace/ajerni/pull/93) at [1e9dd7b](https://github.com/marwan-workspace/ajerni/commit/1e9dd7bc2a7e983c3027cc7336f5a7e3abf2b739). The [GP1 acceptance record](docs/engineering/gp1-acceptance-2026-12-13.md) covers the Amman valuation and Jordan rental source pilots, synthetic listings, private-media recovery, reviewer reassignment, map overlap, large text, search and connected renewal verification. Migrations 054–056 add private snapshots, provider quotas and a boolean permission fix. No production rollout or official release is implied.

The [reliability update](docs/engineering/reliability-review.md) covers stale account responses, transport cancellation, parser errors, shared simulation and money handling, and private listing fingerprints in migration 053. Review the database lock and storage impact before rollout.

[Merged PR #84](https://github.com/marwan-workspace/ajerni/pull/84) adds simulated activation and renewal safeguards through migration 052, protected QR verification, synthetic review workflows, private history, bilingual filter fixes, fictional source lookup and repeatable emulator setup. Mobile retries and account changes have regression coverage. See [the verification record](docs/engineering/execution-state.md) before release.

The integrated development baseline includes connected accounts, listing discovery and owner lifecycle, offers, messaging and viewings, private agreements and inspections, and simulated tenancy operations. Selected recent changes include:

- Participant-only lease expiry notices and Arabic/English entry points. [PR #69](https://github.com/marwan-workspace/ajerni/pull/69)
- Participant renewal proposals and responses that preserve current tenancy terms pending further review. [PR #70](https://github.com/marwan-workspace/ajerni/pull/70)
- Owner transition from reserved to rented with public listing and map visibility coverage. [PR #71](https://github.com/marwan-workspace/ajerni/pull/71)
- Separate extraction and relevance checks for Arabic and English listing search. [PR #72](https://github.com/marwan-workspace/ajerni/pull/72)
- Repository conventions, traceability and reviewable release drafts. [Issue #74](https://github.com/marwan-workspace/ajerni/issues/74)

## Development history

The [historical tag inventory](docs/releases/history.md) records earlier feature checkpoints, audit evidence and exact immutable targets. Published releases will have individual sections here and matching GitHub release notes. [Release policy](docs/releases/README.md)
