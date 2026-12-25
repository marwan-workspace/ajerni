# GP1 final engineering acceptance

Final checkpoint 24 December 2026. Product code: `dev` at `c55c81a90be8f4a9221fb13f9dd3f9ccd1d9a9ca`. Tracks #81, #82 and #137.

See the [completion checklist](gp1-completion-checklist.md) for the feature table, ownership and remaining work.

## Four separate conclusions

| Question | Answer |
| --- | --- |
| Is the GP1 scope implemented? | Yes. All 25 active functional requirements and the four intelligent features are on `dev`. FR-12, FR-15, FR-16, FR-22, AI-03 and AI-06 were removed from scope. |
| Was it tested for the demonstration? | Yes, locally. Automated suites and an Android emulator rehearsal passed with synthetic accounts. The gaps are listed under [Not covered](#not-covered). |
| How accurate are the intelligent features? | Limited evidence only. The figures below come from small samples or from cases written by the team or an AI agent. |
| Is it ready for real users? | No. Legal review, permitted rental data, hosted checks, real identity, signing and payment providers, and a release review are outstanding. |

## What changed in this phase

| PR | Delivered |
| --- | --- |
| [#143](https://github.com/marwan-workspace/ajerni/pull/143) | Copilot asks for rental context before declining a covered topic. Search reads more everyday Jordanian phrasing and asks for a budget review when a range is unclear. |
| [#144](https://github.com/marwan-workspace/ajerni/pull/144) | Arabic agreement PDF starts lines at the right margin. Map neighborhood labels no longer overlap. The heart fills after a save is confirmed. Listing claims were corrected. |

A separate AI review session examined both pull requests. Its blocking findings were fixed before merging, and the required hosted checks passed. The team has not reviewed them separately. Earlier work (#135, #136 and #138 to #141) was already on `dev`.

## Verification

Results are from 24 December 2026. The tested commit `2acabad` has the same tree as `dev` at `c55c81a`.

| Check | Command | Result | Commit |
| --- | --- | --- | --- |
| Flutter analysis and tests | `dart analyze lib test`, `flutter test --no-pub` | No issues. 395 passed, 12 environment-dependent tests skipped | `2acabad` |
| Backend unit | `npm --prefix backend test` | 321 passed | `f43d031`, same backend code as `2acabad` |
| Backend HTTP | `npm --prefix backend run test:e2e` | 67 passed | `2acabad` |
| Backend lint | `npm --prefix backend run lint` | Exit 0, two existing warnings | `f43d031` |
| Connected integration | `node tool/verify.mjs integration` | 11 passed, both private photo restores verified | `2acabad` |
| Connected search | `flutter test --no-pub test/fixture_rental_retrieval_test.dart` with `AJERNI_SEARCH_DEMO=1` | 1 test passed, covering 31 queries | `2acabad` |
| Copilot scope | `node backend/scripts/evaluate-rental-scope.mjs` | 12 matched, 12 refused, 16 citations | `2acabad` |
| Database replay, policies and concurrency | `node tool/verify.mjs database` | Passed on a disposable PostgreSQL 18 | `2acabad` |
| AI fixtures | `node tool/verify.mjs ai` | 10 passed | `a2a0e04` |
| Python valuation | `py -B -m unittest discover -s backend/scripts/valuation` | 30 passed | `a2a0e04` |
| Demo APK | `node tool/verify.mjs demo-android` | Built | `2acabad` |

Current size: 71 migrations, ending with `202612240071_shared_gallery_review.sql`, and 139 API operations, of which 132 are protected and 7 are public. The five-account permission matrix was not rerun in this phase. No endpoint was added after it.

### Android build

- Source `2acabade750c309f238156bfc2c47c84004a0c37`
- File `build/app/outputs/flutter-apk/app-debug.apk`, 254,307,070 bytes
- SHA-256 `E79F08BFB5C8869042CBC3EA88C8A0E6B1424DF97E9445AC372B3705ADAA2522`

It is a debug build with local development configuration. Keep it private.

## Emulator rehearsal

The journeys ran on a Pixel 7 emulator with synthetic accounts, against the shared local API built from `b772793`. Most steps used a build of `8e66ae2`. The map labels, saved heart, Property History and renewal were checked again on the final build above.

| Journey | Observed result |
| --- | --- |
| Guest browsing, search, filters and map | Passed |
| Registration, email confirmation, password recovery and new sign-in | Passed with codes from the local inbox |
| Session restored after the app was stopped | Passed |
| Listing draft, photos, simulated ownership review and publication | Passed |
| Saved home, a private collection and in-app notifications | Passed |
| Message, viewing request, offer of 390 JOD, counteroffer of 405.500 JOD and acceptance | Passed |
| Agreement approval, then a revision to 405.501 JOD | Version 2 was created and needed new approvals |
| Both approvals and both simulated signatures | Passed |
| PDF download and comparison | The original matched. A copy with one changed byte did not |
| Activation, rent charge, recorded payment and 200 JOD deposit | Passed. No money moves |
| Move-in inspection, repair request with a private photo and Property History | Passed |
| Renewal | A one-day term was refused. A six-month proposal was sent |
| Sale estimate, unsupported area size and rent reference | Estimate with range shown, unsupported size declined, reference shown |
| Legal Copilot | Cited answers in English and Arabic. An unrelated question was declined |
| Listing report, false-listing signals and ownership case | A reviewer dismissed the report and approved the case. Signals were shown for review |
| Access by an unrelated account | Nothing shown. The API returned 404 |
| Arabic right-to-left screens and 200% text | No overflow or crash seen on the screens opened |

### Not covered

- Arabic typed into the search field on the emulator, because the input tool cannot type Arabic. Automated tests cover the parser.
- A QR scan with a camera, a physical phone and live push notifications.
- An independent appeal decision, the owner's response to the renewal and completion of the repair. Connected tests cover appeals and tenancy workflows.
- The Copilot context prompt and the corrected Arabic PDF through the running API, which still used the earlier build. Unit tests and a rendered page cover them.

### Known limits

- Neighborhood names appear in English on Arabic screens.
- The home count is the number of loaded listings, not the full catalogue.
- The heart fills after a save in the session or after the saved list loads.
- The Copilot button can cover the end of a control near the bottom of the screen.
- A search such as "min 100, max 150 sqm" can set a budget. The user can edit the filters before searching.
- The Arabic tagline needs a native reader's confirmation.

## Intelligent features

### Sale valuation

> Since 25 December the sale model uses public price data only. The current results are in [the valuation guide](amman-valuation.md#public-data-only--25-december-2026). The sale and advertised-rent figures below record the 24 December version.

A regularized robust regression on the log of asking price per square metre. Full record in [the valuation guide](amman-valuation.md). The table below describes the earlier model. A [refit on an open dataset](amman-valuation.md#open-sale-dataset--24-december-2026) supports more neighborhoods.

| | Original test | Later sample |
| --- | ---: | ---: |
| Advertisements | 160 | 57 |
| Supported | 89 | 31 |
| Model mean absolute error (JOD) | 22,764.57 | 27,280.65 |
| Neighborhood baseline error (JOD) | 26,560.12 | 33,964.21 |
| Reduction | 14.3% | 19.7% |
| Coverage of the nominal 80% interval | 75.3% | 74.2% |

The original test set was reported more than once during development. The later sample was not used for training or tuning, but it is a small convenience sample from one website. Selection bias remains possible, and neither sample establishes accuracy across Amman. The later mean absolute percentage error was 14.0% on supported cases. It is not an accuracy score. All prices are asking prices.

### Rental references

- 29 neighborhood medians from the [Dawarna Rent Index](https://dawarna.com/market/rent-index/), October 2026, CC BY 4.0.
- 11 comparable groups from 193 OpenSooq advertisements, each with at least eight.
- An advertisement identifier is not a verified apartment. A displayed date does not verify a historical price. A billing period does not establish a minimum lease.
- Individual rent prediction stays disabled. It needs 150 verified apartment groups and has none.

The maintainer reports permission for private academic use of the captures. No permission record was seen in this review. Raw files stay outside Git.

### Legal Copilot

Rule-based topic matching over a small set of Jordanian rental passages, with optional ranking of public summaries. The scope check matched 12 of 12 supported topics and refused 12 of 12 unsupported prompts. These are regression cases, not a measure of legal correctness. No qualified reviewer has assessed the content. It gives no answer on deposit deadlines because its passages do not cover them.

### False Listings Detection

A deterministic rule that refers identical processed photos to staff. It is not a trained model and takes no automatic action. In the first 12 synthetic pairs, with shared galleries, precision and recall were 66.7%. In the second 12, labelled by an AI agent, both were 33.3%. See [the detection record](g3-false-listings-detection.md). These samples do not estimate real performance.

### Natural-language search

A deterministic Arabic and English parser that produces editable filters. The 31 connected queries were written during development, so they are regression evidence. Independent relevance judgments remain open.

## Run it again

All worktrees on one computer share the same local stack and database. If it is already running, do not run `start` or `seed`. The `start` command also applies pending migrations, and `seed` writes to the shared database. Seed only a new disposable stack on a computer that has none.

For a new computer:

```powershell
. ./tool/desktop.ps1
npm ci --prefix backend
flutter pub get --enforce-lockfile
npm run build --prefix backend
node backend/scripts/local.mjs start
node backend/scripts/local.mjs seed
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership
```

In a worktree, dot-source `tool/desktop.ps1` from the primary checkout, because the pinned tools are stored there. In a second terminal, dot-source the same script, build the app with `node tool/verify.mjs demo-android`, then follow the [rehearsal guide](gp1-rehearsal.md).

A fresh checkout needs two private inputs for the complete price screens: an authorized market snapshot imported with `import-local.mjs`, and `.ajerni-local-supabase/comparables.json`. Without the second file the reference prices still work and the comparison panel stays hidden. The file must be in the checkout that runs the API.

## Recovery

- Start from `dev`. No product work from this phase exists only on a local branch.
- The primary checkout has untracked `output/` and `tmp/` folders that predate this phase. They were not changed. Do not delete them without review.
- Some older local branches contain commits that are on no remote, including `3b3adf5`, `b70df1b` and `91345fc`. List them with `git log --branches --not --remotes --oneline` and review them before any cleanup.
