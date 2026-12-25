# Ajerni threat model

## Executive summary

A change in the active account, a privileged database operation or a misconfigured recovery target could expose another household’s records. Treat caller identity, participant checks and recovery isolation as release gates. This assessment covers the connected application at `ff00678` and the schema through 059. It identifies credible risks and follow-up checks. It does not certify a hosted deployment.

## Scope and assumptions

The 18 December 2026 review covers Flutter, the NestJS API, Supabase Auth, application data, uploaded media, scheduled work and the build path. Assume an internet-facing pilot with a shared database, HTTPS at the public edge and untrusted clients. The current rehearsal uses synthetic accounts. Only explicit development configuration permits local services. Identity, ownership, signing and payment actions remain simulations. Production payments, government verification and legally binding signatures are outside this model.

Open release questions include the hosted ingress limits, staff access review frequency, tenant record retention, approved recovery window and incident contact. Wider access or retained raw uploads would raise exposure.

## System model

### Primary components

Flutter uses a connected session and typed repositories. The API validates user requests. PostgreSQL enforces permissions and business transitions. Storage receives quarantined uploads. Server-side processors produce normalized media. See the [architecture](../engineering/current-architecture.md), [runtime policy](../deployment/runtime.md) and [API inventory](../api/endpoint-inventory.md).

### Data flows and trust boundaries

- Device → Auth over HTTPS in hosted mode. Passwords, recovery codes and session tokens are sensitive. The [session vault](../../lib/src/data/repositories/connected_session_vault.dart) and account controller govern local persistence and logout.
- Device → API over HTTPS at the proposed edge. The [JWT guard](../../backend/src/auth/supabase-auth.guard.ts) checks asymmetric signatures, issuer, audience, subject, expiry and authenticated role. [Validation](../../backend/src/http/configure-app.ts) rejects undeclared DTO fields.
- API → Supabase via the configured project origin. [Client selection](../../backend/src/supabase/supabase.service.ts) separates public, user and privileged operations. Direct Data API calls must also obey [grants, policies and RPC checks](../database/rls-policy-matrix.md).
- Device → Storage → processor. Reservations control private upload paths. Processed media and protected PDF bytes live in PostgreSQL. [Recovery checks](../deployment/v3-recovery.md) distinguish these stores.
- API → optional source ranker over HTTPS. [Ranking](../../backend/src/legal-copilot/source-ranking.ts) receives bounded topic information and public material. [Valuation](../../backend/src/valuation/property-valuation.ts) checks supported segments before estimating.
- Scheduled SQL → notification records. Review [viewing](../../supabase/operations/schedule-viewing-reminders.sql) and [lease](../../supabase/operations/schedule-lease-expiry-reminders.sql) schedules separately from application code.
- Pull request → CI runner → candidate artifact. [Checks](../../.github/workflows/checks.yml) use read-only repository contents and pinned actions. A successful build grants no deployment authority.

#### Diagram

```mermaid
flowchart LR
  Device --> Auth
  Device --> API
  Device --> Quarantine
  API --> Auth
  API --> Database
  API --> Ranker
  Quarantine --> Processor
  Processor --> Database
  Scheduler --> Database
  Database --> Recovery
  CI --> Artifact
```

## Assets and security objectives

| Asset | Why it matters | Objective |
| --- | --- | --- |
| Access tokens, private addresses and reports | Exposure permits impersonation or identification | Confidentiality, integrity |
| Messages, photos and property history | Evidence belongs to a particular tenancy | Confidentiality, integrity, availability |
| Versions, approvals, PDF hashes and ledger entries | Participants rely on an exact historical record | Integrity, availability |
| Service credentials, backups and builds | A single failure can affect many accounts | Confidentiality, integrity, availability |

## Attacker model

### Capabilities

Guests can browse and submit arbitrary input. An account holder can use their own valid session outside the Flutter UI. Staff permissions can change during an active session. An external contributor can propose changes. Operators can accidentally restore stale configuration.

### Non-capabilities

Ordinary users have no assumed access to server secrets, signing infrastructure, staff credentials or the database administrator role. A lost unlocked device remains a separate risk.

## Entry points and attack surfaces

| Surface | Boundary and evidence | What to verify |
| --- | --- | --- |
| Public routes and private controllers | Device to [HTTP API](../api/endpoint-inventory.md) | Missing token, incorrect role, private response caching |
| Drafts, media and reports | User to [database](../database/README.md) | Owner, participant and reviewer checks when the UI is bypassed |
| Source questions and snapshots | API to [pilot](../engineering/jordan-copilot.md) | No private question sent for ranking, abstain without support |
| Jobs, recovery and releases | Operator to [release environment](../releases/README.md) | Authorized destination, reviewed artifacts, one scheduler |

## Top abuse paths

1. A shared device changes account while a draft is open. Stale UI could reveal a private address.
2. A user requests another tenancy’s document or evidence. Missing participant checks could disclose private media.
3. A former reviewer retains a session. Stale assignment checks could permit a moderation decision.
4. A retry reuses an obsolete revision. Incorrect transaction checks could change an agreement or duplicate a charge.
5. Repeated uploads or requests consume resources. A retained raw image could disclose location metadata.
6. Unreviewed text or valuation data influences recommendations. Unsupported output could mislead a tenant.
7. A stale restore or compromised build changes environment boundaries. Wrong grants or overlapping jobs could expose records or duplicate reminders.

## Threat model table

Likelihood describes residual opportunity under the stated assumptions. Priorities rank verification needs.

| ID | Source and prerequisite | Action and impact | Existing control | Gap and mitigation | Detection | Likelihood | Impact | Priority |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| TM-001 | Shared device during session change | Read stale credentials or draft | Actor-bound UI and masking, reviewed below | Verify OS previews and delayed responses on devices | Session-switch regression | Medium | High | high |
| TM-002 | Authenticated outsider with resource reference | Read private records | Participant policies and [boundary tests](../../supabase/tests/gp1-reviewer-and-history-boundaries.sql) | Repeat against restored media and all privileged reads | Aggregate denied reads by route | Medium | High | high |
| TM-003 | Reassigned staff | Decide another reviewer’s case | [Independent appeal tests](../../supabase/tests/g3-listing-report-appeals.sql) | Revoke mid-session and retry in staging | Audit decisions after reassignment | Low | High | high |
| TM-004 | Participant retry or competing command | Alter accepted terms or duplicate money history | [Tenancy](../../supabase/tests/g5-simulated-tenancy.sql) and [ledger](../../supabase/tests/g5-simulated-rent-ledger.sql) tests | Rehearse lost acknowledgements after recovery | Reconcile revision and event counts | Medium | High | high |
| TM-005 | Repeated public or authenticated requests | Exhaust processing or expose unprocessed uploads | Quarantine and [message limits](../../supabase/tests/g2a-message-rate-limit.sql) | Set edge budgets and verify cleanup under load | Alert on 429, 503 and quarantine age | Medium | Medium | medium |
| TM-006 | Untrusted question or snapshot | Mislead user or disclose context | Topic scope, restricted ranking and eligibility checks | Require reviewed sources and independent holdouts | Count abstentions and failures without prompts | Medium | Medium | medium |
| TM-007 | Misconfiguration or privileged access | Restore unsafe permissions or publish wrong image | Runtime policy, pinned CI and isolated rehearsal | Validate a separate restore target and artifact provenance | Compare grants, versions and job counts | Low | High | high |

## Criticality calibration

Critical means confirmed cross-tenant disclosure at scale or compromised privileged credentials. High covers a single private document disclosure or unauthorized approval. Medium covers bounded service degradation or misleading unsupported guidance. Low covers harmless display inconsistency or missing non-sensitive operational labels.

## Focus paths for security review

Independent code review of `3f43eb8` found no confirmed new access-control regression in these two flows. This was a focused source and test review. Hosted behavior and physical-device privacy remain open.

| Path | Review and next evidence | Threat |
| --- | --- | --- |
| [Account screen](https://github.com/marwan-workspace/ajerni/blob/f43d0311e2a4/lib/src/features/auth/connected_account_screen.dart#L122) | Both the account route and shell use this screen. It remasks on blur or inactivity, clears the password after submit, cancels autofill before recovery and clears fields on sign-out. [Tests](https://github.com/marwan-workspace/ajerni/blob/3f43eb8d6a5b/test/connected_sign_in_test.dart) cover masking and failed submission. Verify task-switcher previews and native autofill separately. | TM-001 |
| [Owner editor](https://github.com/marwan-workspace/ajerni/blob/5ae7e3584bc2/lib/src/features/listing/connected_owner_listings_screen.dart#L488) | New and edited drafts use a lessor-bound editor. The [confirmation](https://github.com/marwan-workspace/ajerni/blob/5ae7e3584bc2/lib/src/features/listing/connected_owner_listings_screen.dart#L272) checks the actor and omits the private address. [Tests](https://github.com/marwan-workspace/ajerni/blob/3f43eb8d6a5b/test/owner_draft_flow_test.dart) cover owner switching and an uncertain create response. Reconcile inventory before retrying a timed-out creation. Repeat a switch during an outstanding save. | TM-001, TM-004 |
| [HTTP challenge test](../../backend/test/auth-boundaries.e2e-spec.ts) | Missing credentials are tested separately from valid but unauthorized accounts. Repeat privileged access checks with the restored identity mappings. | TM-002, TM-003, TM-007 |

Use the [private reporting procedure](../../SECURITY.md). Record route names, request identifiers and aggregate outcomes. Exclude raw tokens, uploaded media, legal questions, identity fields and private addresses.
