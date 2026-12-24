# GP1 final engineering acceptance · handoff for independent review

Prepared 24 December 2026 against `dev` at `a2a0e04a92eda4968a15ce5cdc4eb54192594566`. Tracks #81, #82 and #137.

## Read this first

- **No product code changed in this pass.** It was stopped during the repository audit, before implementation began. The only new work is this document and a pointer in `AJERNI_HANDOFF.md`.
- **No teammates were started.** Four workstream branches were created and are still identical to `dev`. They have nothing to push or review.
- Everything under "Previously merged work" was already on `dev`.
- This pass adds fresh local results for some checks, a comparison of the report and slides with the code, and an ordered list of remaining work.

Evidence labels used below:

| Label | Meaning |
| --- | --- |
| **Rerun** | Executed in this pass, on a checkout whose tree is identical to `dev` at `a2a0e04` |
| **Hosted** | GitHub Actions result on `a2a0e04`, read in this pass |
| **Earlier log** | Result read from the previous session's local log, not repeated |
| **Recorded** | Stated in tracked documentation, not repeated |

## Workstreams

All five branches start from `a2a0e04`. Checkouts are worktrees under the ignored `.ajerni-tools/` directory.

| Workstream | Branch | Checkout | Final commit | PR | State |
| --- | --- | --- | --- | --- | --- |
| Lead, documentation | `docs/137-gp1-final-acceptance` | `fa-lead` | Head of the PR | [#142](https://github.com/marwan-workspace/ajerni/pull/142) | Open for review |
| Valuation and data | `feat/82-valuation-quality` | `fa-valuation` | `a2a0e04` (no commits) | None | Not started, local only |
| Copilot and detection | `feat/81-copilot-and-detection` | `fa-ai` | `a2a0e04` (no commits) | None | Not started, local only |
| Search and mobile | `feat/137-search-and-mobile-acceptance` | `fa-mobile` | `a2a0e04` (no commits) | None | Not started, local only |
| Backend, database, security | `test/137-backend-acceptance` | `fa-backend` | `a2a0e04` (no commits) | None | Not started, local only |

## New in this pass

Features completed: none. Product defects fixed: none.

One documentation defect was confirmed. The report and slide 11 quote the sale model of 12 December, which was replaced locally on 23 December. See [Sale valuation](#sale-valuation) and the corrections below.

## Previously merged work

| PR | Delivered |
| --- | --- |
| #135 | Rental identities preserved across repeated imports; later sale evaluation |
| #136 | GP1 emulator acceptance and related defect fixes |
| #138 | Rental evidence validation; extended AI evaluation |
| #139 | Paired sale comparison; bilingual Copilot and Arabic room filters; offline photo comparison |
| #140 | Singular and plural result counts in Arabic and English |
| #141 | Optional comparable asking-rent groups in the API and both price screens |

There were no open pull requests when this pass began. The latest checks on `dev` had passed.

## Verification

### Checks with results

Rerun commands used the `final-api` checkout with a clean working tree. Its commit is `b772793`; `git diff` against `a2a0e04` is empty. Load the SDK paths first with `. ./tool/desktop.ps1`.

| Check | Command | Result | Evidence |
| --- | --- | --- | --- |
| Backend unit | `npm --prefix backend test -- --runInBand` | 297 passed, 15 suites | Rerun |
| Backend HTTP | `npm --prefix backend run test:e2e -- --runInBand` | 67 passed, 5 suites | Rerun |
| Backend lint | `npm --prefix backend run lint` | Exit 0, two `no-misused-spread` warnings in `src/valuation/comparables.spec.ts` lines 44–45 | Rerun |
| AI fixtures | `node tool/verify.mjs ai` | 10 passed | Rerun |
| Inbox delivery and photo similarity | `node --test backend/scripts/inbox-delivery.test.mjs backend/scripts/gp1-ai/photo-similarity.test.mjs` | 9 passed | Rerun |
| Copilot scope | `node backend/scripts/evaluate-rental-scope.mjs` | 12 matched, 12 refused, 16 citations | Rerun |
| API inventory | `node docs/api/inventory.mjs --check` | Exit 0 | Rerun |
| Python valuation | `py -B -m unittest discover -s backend/scripts/valuation` | 30 passed (Python 3.14.7, NumPy 2.5.4) | Rerun |
| Local API health | `GET http://127.0.0.1:3000/api/v1/health` | `status: ok` | Rerun |
| Hosted checks | [Run 51537302049](https://github.com/marwan-workspace/ajerni/actions/runs/51537302049) | backend, mobile, postgres-policies and local-backend passed; verify-tag skipped | Hosted |
| Flutter analysis and standard tests | `node tool/verify.mjs mobile` | 333 passed, 12 skipped; run with uncommitted changes on `ecc7d6a` | Earlier log `mob141.log` |
| Connected integration | `node tool/verify.mjs integration` | 11 passed; both private photo restores verified | Earlier log `integ141.log` |
| Connected search | `flutter test --no-pub test/fixture_rental_retrieval_test.dart` with `AJERNI_SEARCH_DEMO=1` | 1 passed; recorded as covering 31 queries | Earlier log `search141.log` |
| Demo APK | `node tool/verify.mjs demo-android` | Built from `b772793` | Earlier log `build141.log` |

The rerun checks used the system Node 26.13.1. The project toolchain is Node 24.24.0. The earlier logs are in the ignored `.ajerni-tools/` directory.

The APK is `.ajerni-tools/final-api/build/app/outputs/flutter-apk/app-debug.apk`, 254,302,896 bytes, SHA-256 `ECC6196DCCCD3C0B7E8982400A6B7B66568A6740A501B5F98E017D77244C0827`. The file was hashed in this pass. It was not installed or opened. It contains local development configuration, so keep it private.

### Failed

No product check failed. One batch of commands first failed because it ran from the wrong directory. It passed when repeated from the repository root.

### Skipped in this pass

| Check | Reason |
| --- | --- |
| Flutter analysis, Flutter tests, connected integration, connected search | About 1.3 GB of 15.8 GB RAM was free, and the pass was stopped |
| Android build and emulator journeys | Same reason. No emulator was running |
| `node tool/verify.mjs database`, including policy and concurrency replay | Pass stopped. The hosted `postgres-policies` job passed |
| `openapi:check` | It rebuilds `backend/dist`, which the running demonstration API uses |
| Live five-account permission matrix | It writes records to the demonstration database |

### Unfinished

These parts of the acceptance brief were not started: valuation improvements, wider Copilot evaluation, new detection signals, new search phrasing, the screen-by-screen UI review, the security review, performance measurement, the 33-step emulator rehearsal, new screenshots and the scored completion table. No completion percentage is given because the criteria behind it were not checked.

## AI features, metrics and limits

### Sale valuation

A regularized robust regression on log asking price per square metre. Training data is a private one-day OpenSooq export of 1,327 rows, of which 964 were eligible (646 training, 158 calibration, 160 test).

The local database holds two snapshots. This pass read their stored metrics:

| | `a094e3f21eb4` · imported 12 December · inactive | `59ce7b14fc37` · imported 23 December · **active** |
| --- | ---: | ---: |
| Supported test cases | 89 of 160 | 89 of 160 |
| Mean absolute error (JOD) | 23,085.81 | **22,764.57** |
| Neighborhood baseline error (JOD) | 26,560.12 | 26,560.12 |
| Reduction against baseline | 13.1% | **14.3%** |
| Coverage of the nominal 80% interval | 71.9% | 75.3% |
| Median absolute percentage error | 11.9% | 12.8% |

Later sample, recorded: 31 of 57 cases supported, MAE 27,280.65 JOD against 33,964.21 for the baseline (19.7% lower), mean absolute percentage error 14.0%.

Limits: the 160-row test set has been reported more than once, so it is not a fresh holdout. Interval coverage is below its target. The figures describe asking prices, not completed sales. A 14.0% error must not be presented as "86% accuracy".

### Rental references and comparable rents

- 29 neighborhood medians from the [Dawarna Rent Index](https://dawarna.com/market/rent-index/), October 2026, CC BY 4.0.
- 11 comparable asking-rent groups from 193 OpenSooq ads. The local file was confirmed to contain 11 groups in this pass. The source captures held 920 records and 747 distinct ad identifiers.
- Ad identifiers are not verified apartments. Dates displayed in ads are not verified price observation dates. Yearly billing does not prove a twelve-month lease.
- **Individual rent prediction is correctly disabled.** The evidence has zero verified apartment groups against the required 150.

The captures were collected privately for academic use. The maintainer reports having permission; this pass did not see a permission record. Raw files stay outside Git.

### Legal Copilot

Rule-based topic matching over a small set of Jordanian rental passages, with optional Gemini ranking of public summaries.

- Local scope check: 12 of 12 supported topics matched and 12 of 12 unsupported prompts refused (rerun).
- Paraphrase set: 8 of 10 intended topics after tuning, 6 of 6 refusals (recorded). The questions were written by an AI agent and were 0 of 10 before tuning.
- Known misses: apartment care and a broken heater when the question gives no rental context.
- It gives no answer on deposit deadlines, because the available passages do not cover them.

These checks measure topic selection. They do not measure legal correctness, and no qualified reviewer has assessed the content.

### False Listings Detection

A deterministic rule that refers identical processed photos to authorized staff. It is not a trained model and takes no automatic action.

| Synthetic set (recorded) | Queue | TP | FP | TN | FN | Precision | Recall |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| First 12 pairs | With shared galleries | 4 | 2 | 4 | 2 | 66.7% | 66.7% |
| Second 12 pairs, AI-labeled | With shared galleries | 2 | 4 | 2 | 4 | 33.3% | 33.3% |
| Second 12 pairs, AI-labeled | Cross-city | 1 | 2 | 4 | 5 | 33.3% | 16.7% |

The samples are small and synthetic. They do not estimate performance on real listings. The thumbnail similarity experiment is offline only and has not been tried on real apartment photos.

### Natural-language search

A deterministic Arabic and English parser that produces editable filters. The connected check covers 31 authored queries against seeded listings (recorded). It tests whether the right listings are returned, not ranking quality.

## Database, API and setup

This pass changed no database object, migration, endpoint or dependency. Current state:

- 71 migrations, ending with `202612240071_shared_gallery_review.sql`.
- 53 application tables in the running local database: 25 in `public`, 28 in `ajerni_internal`.
- 139 operations on 110 paths: 132 protected and 7 public.

A fresh checkout needs two private inputs for the full valuation demonstration: an authorized market snapshot imported with `import-local.mjs`, and `.ajerni-local-supabase/comparables.json`. See [the valuation guide](amman-valuation.md). Without the second file, reference prices still work and the comparison panel stays hidden.

### Run the demonstration

The API and six Supabase containers were running when this document was written, and were left running. To start them again, from `.ajerni-tools/final-api`:

```powershell
. ./tool/desktop.ps1
node backend/scripts/local.mjs start
node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership
```

Seed only a new disposable stack. The [rehearsal guide](gp1-rehearsal.md) covers seeding and the emulator.

## Uncommitted work and recovery

All 18 worktrees were checked for staged, unstaged and untracked files, and for commits missing from every remote branch. None of the checked-out branches has unpushed commits.

- The primary checkout, on `test/79-full-op-coverage-and-staging-checks` at `355a784`, has two untracked folders, `output/` and `tmp/`. They predate this pass. Their contents were not reviewed, and they were not changed.
- Some older local branches that are not checked out contain commits on no remote, including `3b3adf5`, `b70df1b` and `91345fc`. They also predate this pass. List them with `git log --branches --not --remotes --oneline`. Do not delete those branches without review.
- To continue a workstream, open its checkout, run `git fetch origin`, confirm `git log -1` shows `a2a0e04`, and bring the branch up to date with `dev` before working.
- To discard an unused workstream, first confirm `git status` is clean, then use `git worktree remove`.

## Remaining work, by importance to the submission

1. Correct the sale valuation figures in section 4.10.3 and on slide 11.
2. Rehearse the full demonstration on the Android emulator with the APK above, and record each step as passed, failed or blocked.
3. Apply the remaining chapter corrections below.
4. Rerun Flutter, integration and database checks on `a2a0e04` with enough free memory.
5. Review Arabic and English screens for clipping, spacing and untranslated text, including 200% text size.
6. Copilot: ask a clarifying question when a rental question lacks context, instead of only declining.
7. Detection: evaluate edited and same-city photo reuse offline, with labels written independently.
8. Search: evaluate Jordanian phrasing that was not used during development.

Outside GP1, or needing someone else: qualified Jordanian legal review, independent human labels, verified apartment-level rental data, and hosted release checks.

### Suggested issue disposition

Keep #81, #82 and #137 open. Their remaining items need external reviewers, data or a hosted environment. The reviewer may prefer to record the GP1 portion as complete and move the rest to a later milestone.

## Corrections for Chapters 1–4

Compared with `Ajerni GP1 Report 2 .docx`, last modified on 24 December 2026. All of Chapter 1's own text except the related-work comparison was read, along with the scope, AI, API, interface, security, sprint and evaluation sections. Long paragraphs in those sections were partly read in shortened form. The rest was searched for status wording, names and figures. Every quotation below was matched against the full report text. Diagram images were not inspected. No academic file was edited.

| Section | Current text | Correction |
| --- | --- | --- |
| 1.1 | "NestJS and Fastify for the web interface" | "NestJS and Fastify for the backend API" |
| 1.1.1 | "False Listing Identification" | "False Listings Detection" |
| 2.4.1, after Table 2.5 | "Fake Listings were included" | "False Listings Detection were included" |
| 2.4.1, Table 2.5 note | "Physical inspection, hosted area acceptance and external legal and AI checks remain." | "Hosted acceptance and external legal and AI review remain outside the GP1 demonstration, which uses the Android emulator." |
| 2.4.2 | "Separate from GP1, a dedicated web site, court information and recognized digital signatures are also used." | "A public website, court information and legally recognized digital signatures are outside GP1." |
| 2.5.3, Table 2.8, US18 | "Compare the rent estimates with a simple estimate based on similar listings." | "Compare sale estimates with a neighborhood baseline. Show rental references and advertised rent ranges separately. Report insufficient data for an individual rent estimate." |
| 2.9.1 | Uses a deposit question as the example of a sourced Copilot answer | Use a repair-responsibility question. The Copilot declines deposit deadline questions because its sources do not cover them. |
| 2.9.1 and 2.10.3 | Rental valuation described only as references and pending estimates | Add: "Where at least eight comparable ads exist, the app also shows the median and middle half of advertised rents, with the sample size, date and billing period." |
| 2.11 | "Mobile device testing and hosted test acceptance are also pending." | "GP1 is demonstrated on the Android emulator. Physical-device and hosted acceptance are outside its scope." |
| 3.4.4 | "it is advised to use GP1" | "The Legal Copilot and valuation are recommended GP1 pilots." |
| 3.5.5, FR-11 / AI-04 | Sale estimates and neighborhood references only | Add: "Where an eligible sample exists, show the range of advertised rents separately from the reference. Do not present it as a prediction." |
| 4.7.3 | "213 standard Flutter test cases" | Keep it as the 19 December figure and say so. The current count is 333. |
| 4.7.3, 4.8.3, 4.8.4, 4.10.2 | Physical-device or hardware checks described as pending GP1 work | State that GP1 uses the Android emulator and that physical-device testing was not performed. |
| 4.10.2 | Reviewers check photos used "for different locations" | Add that an optional queue also covers shared photo galleries within the same city. |
| 4.10.3 | "302 tests" and "12 test properties" | "333 standard Flutter tests, 11 connected tests, and a connected search test covering 31 bilingual queries" |
| 4.10.3 | "The mean absolute error was 23,086 JOD" | "The mean absolute error was 22,765 JOD, compared with 26,560 JOD for the neighborhood baseline, a reduction of 14.3%." |
| 4.10.3 | No later evaluation | Add: "On a later sample, 31 of 57 cases were supported, with a mean absolute error of 27,281 JOD against 33,964 JOD for the baseline." |
| 4.11 | "re-submitting and resubmitting for previous agreement versions" | "how the app handles retries and outdated agreement versions" |

### Confirmed as correct

- The column names in Tables 4.3–4.12 match the running local database exactly: ten tables, with none missing and none extra. Types, keys and nullability were not compared.
- 139 API operations, 132 of them private, and 297 unit and 67 HTTP tests.

### Diagrams

| Item | Change needed |
| --- | --- |
| ERD and table names | None from recent work. #141 added no table or migration |
| API count | None. It remains 139 |
| Use case, class, object, sequence, activity and state diagrams | None identified from recent changes. The images still need a visual check |
| Valuation sequence diagram | The report has none. If one is added, show sale estimate, rental reference with optional comparable rents, and insufficient data as separate branches |
| Actors | No new actors |

### Presentation

- **Slide 11:** change "13.1% lower" to "14.3% lower", and "23,086 JOD" to "22,765 JOD". Keep 89 supported listings and 26,560 JOD.
- **Slide 15:** the counts agree with the tracked permission matrix and the earlier integration log. Neither was rerun in this pass.
- Slide text was read for slides 1–20. Images, speaker notes and animations were not checked.

## Review checklist

1. Confirm the diff contains documentation only: `git diff --stat a2a0e04...docs/137-gp1-final-acceptance`.
2. Confirm which sale snapshot is active in the local database, since the main correction depends on it.
3. Rerun the skipped checks listed above.
4. Complete the emulator rehearsal before treating GP1 as accepted.
