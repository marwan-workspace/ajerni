# Ajerni — Customer Experience & Frontend Completion Handoff (for Codex)

Prepared for independent final review, backend/authorization verification, and integration by Codex.

## 1. Git & Ownership Summary

| Field | Verified Value |
|---|---|
| Integration worktree | `C:\Users\user\Desktop\marwan-workplace (github)\ajerni\.ajerni-tools\pr121-ci-recovery` |
| Branch | `feat/76-connected-design-integration` |
| Pull Request | PR #122 (`https://github.com/marwan-workspace/ajerni/pull/122`, **OPEN, draft, unmerged**) |
| Preserved references | PR #121 (`OPEN`, `e42c32e340ec9d3c6908d9c19cac7738ae499f2c`), `dev` (`a6d10d6`), `main`, backup branches, and Codex/reference worktrees untouched |
| Starting checkpoint SHA | `542247b661dd1dff539af9976674ad7459e6b1d1` |
| Final code commit SHA | `18ace5e682316a7af8bd015f5d1bf6b1a0e630e2` |
| Author identity preserved | `marwanshashtari <marwanshashtari5@gmail.com>` |

**Strict file-ownership compliance:** Zero files were edited in `backend/`, `supabase/`, `lib/src/data/repositories/`, `.github/workflows/`, or connected integration tests. Shared database and background services were not reset or restarted.

### Scoped Commits Added Since `542247b`
1. `35ea0a0` — `feat(auth): unify customer sign-in, server-role staff routing, and password confirmation (#75)`
2. `52ab103` — `feat(ux): add persisted theme switcher, logout confirmation, and prototype copy cleanup (#75, #76)`
3. `cd7d29b` — `fix(profile): use dialogContext inside logout confirmation dialog and strengthen validation assertions (#75)`
4. `18ace5e` — `fix(a11y): wrap language switcher row on ProfileScreen at 320px/200% Arabic text (#75)`
5. Documentation commit immediately on top of `18ace5e` adding this handoff.

---

## 2. Authentication Architecture & Security Behavior

All customer-facing authentication now uses **one unified email-and-password experience**:

- **Removed public admin sign-in entry:** Deleted the public `"Admin sign in"` (`adminSignIn`) button from `MarketLoginScreen` (`lib/src/features/auth/market_login_screen.dart`).
- **Redirected legacy route:** Connected `app_router.dart` redirects `/admin-login` -> `/login` (`fixtureRouter` remains isolated for fixture-only `mock_admin_test.dart`).
- **Server-provided role enforcement:** `MarketLoginScreen` authenticates every user via `connectedAccountProvider.notifier.signIn(email, password)` (`POST /auth/v1/token` + `GET /api/v1/profiles/me`). Administrative privileges come exclusively from the server-returned `ConnectedProfile.role == 'admin'`, never from an email address, hardcoded list, client-side role button, or local preference.
- **Staff routing & ordinary-user isolation:**
  - `BrandRevealScreen` and `_WelcomeGate` route server-verified `admin` sessions straight to `/browse/account/admin` and ordinary customers to `/browse`.
  - `ProfileScreen` and `ConnectedAccountScreen` show the `Staff workspace` tile strictly when `profile.role == 'admin'`.
  - `ConnectedAdminScreen` fails closed for any non-admin (`profile == null || profile.role != 'admin'`) with a safe `Browse marketplace` recovery button instead of a dead-end screen, and provides staff an AppBar shortcut to return to `/browse` alongside Sign out.
- **Complete Registration & Password Recovery (`ConnectedEmailCodesScreen`):**
  - Added **Confirm password** input with independent visibility toggle, localized tooltips, and client-side mismatch validation on both Registration (Step 1) and Password Recovery (Step 2).
  - Added client-side minimum 8-character password validation on registration (`emailCodesPasswordTooShort`), valid email format validation (`emailInvalid`) on sign-in, `AutofillGroup` + `TextInput.finishAutofillContext()`, keyboard `textInputAction` / `onSubmitted` chaining, and `WidgetsBindingObserver` lifecycle password re-masking.
  - Preserved privacy-preserving recovery messages (`emailCodesRecoverSubtitle`, `emailCodesSent`) that never disclose whether an email is registered, plus full `RecoveryCodeConsumed`, HTTP `429`, resend, and change-email flows.
  - Returning to `MarketLoginScreen` after registration or password recovery now prefills the email and displays the `emailCodesSignInReady` confirmation SnackBar.
  - Fixed RTL back icon double-flip in `ConnectedEmailCodesScreen` (uses `Icons.arrow_back` directly).

---

## 3. Changed Screens, Confirmed Defects & Fixes

| Screen / Component | File(s) | Confirmed Customer Defect | Fix Applied |
|---|---|---|---|
| **Unified Sign In** (`S02`) | `lib/src/features/auth/market_login_screen.dart`, `lib/src/core/router/app_router.dart`, `lib/src/core/widgets/brand_reveal_screen.dart` | Public `"Admin sign in"` button exposed to customers; staff rejected on normal sign-in; missing email format check, `AutofillGroup`, and post-recovery SnackBar. | Removed public admin button; redirected `/admin-login` -> `/login`; unified sign-in through `connectedAccountProvider`; routed server-verified staff to `/browse/account/admin`; added email validation, autofill finish, and recovery SnackBar. |
| **Registration & Password Recovery** (`S04`, `S05`) | `lib/src/features/auth/connected_email_codes_screen.dart` | No Confirm Password field; no min-length check on registration; no lifecycle password re-masking; missing step subtitles; double-flipped Arabic RTL back arrow. | Added Confirm Password + visibility toggle + mismatch check; min-8-char registration check; `WidgetsBindingObserver` masking; privacy-preserving step subtitles; keyboard actions; single-flip `Icons.arrow_back`. |
| **Settings & Appearance** (`S21`, `S36`) | `lib/src/features/profile/settings_screen.dart`, `lib/src/core/theme/theme_controller.dart`, `lib/src/app.dart` | No customer Light/Dark/System theme switcher; Help & Support showed `"placeholder in this build"`; Privacy opened Legal Copilot privacy copy (`"local server"`); Version showed `"0.1.0 (GP1)"`. | Added persisted `ThemeController` + Awni Appearance `SegmentedToggle` (`System`/`Light`/`Dark`); added real bilingual Help & Support and Privacy Policy dialogs; updated Version to `1.0.0`. |
| **Profile Hub** (`S14`) | `lib/src/features/profile/profile_screen.dart` | One-tap accidental logout with no confirmation; `context.t` inside dialog risked deactivated-ancestor error; Language `Row` overflowed by 35px at 320px/200% real Arabic text. | Added bilingual logout confirmation dialog using `dialogContext.t`; strictly gated `Staff workspace` on server `connected.role == 'admin'`; converted Language card to responsive `Wrap` + scrollable `SegmentedToggle` (0 overflow at 320px/200% AR). |
| **Property Details** (`S17`) | `lib/src/features/listing/public_discovery_screen.dart` | Generic prototype `"Simulation environment"` banner appeared on every public listing detail page. | Removed generic prototype banner from Property Details while preserving truthful simulation disclosures at actual simulated decision points (identity, ownership, signing, payments/CliQ). |
| **Account Hub & Legal Copilot** (`S16`) | `lib/src/features/auth/connected_account_screen.dart` | Debug-only link opened legacy `RentalLawScreen` instead of Awni's `CopilotScreen`; staff signing in via Account tab had no direct Staff Workspace entry. | Unified Legal Copilot entry to `/browse/account/copilot` (`CopilotScreen`); added server-role-gated `Staff workspace` tile for `profile.role == 'admin'`. |
| **Staff Workspace** (`S38`) | `lib/src/features/admin/connected_admin_screen.dart` | Ordinary signed-in users hitting `/browse/account/admin` landed on a dead screen with no exit; authorized staff lacked a direct button back to Marketplace/Profile. | Added safe `Browse marketplace` recovery button on denial state and AppBar marketplace shortcut for authorized staff. |
| **Bilingual Copy** | `lib/src/core/l10n/translations_en.dart`, `lib/src/core/l10n/translations_ar.dart` | Exposed `"local test inbox"`, `"local server"`, `"simulation credentials"`, `"placeholder in this build"`, and stale phone wording in `editProfileSubtitle`. | Cleaned all customer-facing prototype/developer wording in EN and AR while retaining explicit truthful simulation disclosures where required. |

---

## 4. Remaining Visual Differences (Intentional vs `e42c32e`)

All 38 original screens (`S01`–`S38`) are accounted for (see also `docs/engineering/awni-final-parity-matrix.md`):
- **Intentional product/scope adaptations (`ID-BR`):**
  - `S03` (`AdminLoginScreen`): Public customer route `/admin-login` redirects to unified `/login` per Section 4 security & UX requirement (staff access is purely server-role gated).
  - `S08` (`ListingsMapView`): Approximate Jordan map fallback preserves approximate location privacy without requiring a paid `MAPS_API_KEY`; native street tiles remain ready behind `AJERNI_NATIVE_MAP=true`.
  - `S11` (`NotificationsScreen` mock tab): Connected shell cleanly separates private Messages (Tab 1) from persistent Notifications Inbox.
  - `S23`, `S24`, `S25`, `S26`, `S27`, `S28`, `S29`: Connected multi-revision offer thread, decoupled simulated identity, offer-first agreements (independent contracts excluded by scope), and versioned bilingual agreement review + inline simulated signing/PDF/verification.
- **Justified connected additions (`VE-CA`):** Real WebP covers, exact 3-decimal JOD precision, natural-language search, Appearance switcher, logout confirmation, local PDF SHA-256 verification, and removal of fabricated ratings/reviews/verification badges.

---

## 5. Missing or Optional Backend Dependencies for Codex

No hard backend blocker prevented completing this frontend pass, and all existing auth/recovery endpoints worked cleanly through `ConnectedAccountRepository` and `EmailCodesRepository`. Optional follow-ups for Codex to evaluate during backend/integration review:

1. **Deep-link / URL-based password recovery (optional):** Currently password recovery uses email OTP codes (`POST /auth/v1/recover` + `POST /auth/v1/verify` + `PUT /auth/v1/user`), which works end-to-end without leaving the app. If hosted production later sends magic recovery links instead of OTP codes, Codex will need to coordinate Supabase redirect URLs + Android/iOS deep-link handling.
2. **Optional `phone` profile field:** `EditProfileScreen` hides phone editing in connected mode because `profiles` currently persists `full_name` only.
3. **Optional `GET /api/v1/agreement-verification/:id` JSON variant:** Current fail-closed HTML digest extraction works, and Codex already paired it with local PDF byte comparison.
4. **Server-side authorization double-check:** Codex should independently verify that all staff/admin endpoints reject ordinary `tenant`/`lessor` JWTs (client-side hiding/redirection is purely UX defense-in-depth).

---

## 6. Verification & Actual Results (`18ace5e682316a7af8bd015f5d1bf6b1a0e630e2`)

| Check | Command | Outcome | Counts / Notes |
|---|---|---|---|
| Diff hygiene | `git diff --check` | **PASS** | Clean |
| Static analysis | `flutter analyze --no-pub --no-fatal-infos lib test tool` | **PASS** | **0 issues** |
| Full Flutter suite | `node tool/verify.mjs mobile` | **PASS** | **272 passed, 12 service-gated skips, 0 failed** (includes 6 new tests in `test/customer_experience_auth_test.dart`, strengthened `test/connected_signup_recovery_test.dart`, `test/connected_account_test.dart`, and `test/listing_photos_copilot_and_auth_test.dart`) |
| Hosted CI on PR #122 | `gh pr checks 122` | Verified immediately after push | Watch all required checks (`metadata`, `backend`, `postgres-policies`, `local-backend`, `mobile`) |

*Note: Backend, database, and connected integration suites (`node tool/verify.mjs backend database integration`) remain Codex-owned verification gates; zero backend/database/repository files were modified in this pass.*

---

## 7. Screenshot & PDF Evidence Locations (Private / Untracked)

Brand-new evidence directory preserving all earlier `01`–`08` directories untouched:
`ajerni documents/V3 Overhaul/11 Screenshots/Awni Final Integration/09 Customer Experience Completion/`

- `01 Original Reference/` — **76 PNGs** (38 EN + 38 AR verbatim from `e42c32e`)
- `02 Connected Final/` — **76 PNGs** (38 EN + 38 AR; all modified screens freshly rendered at `18ace5e` with bundled `DM Sans`, `IBM Plex Sans Arabic`, `MaterialIcons`, and Amman photography)
- `03 English Comparisons/` — **38 PNGs** (`S01`–`S38` side-by-side `e42c32e` vs `18ace5e`)
- `04 Arabic Comparisons/` — **38 PNGs** (`S01`–`S38` side-by-side `e42c32e` vs `18ace5e`)
- `05 New Auth & Recovery/` — **12 PNGs** (`N01`–`N12`: unified login EN/AR/Dark without admin button, registration confirm-password mismatch EN/AR, recovery Step 2 confirm-password EN/AR, Settings Appearance switcher EN/AR/Dark, Profile logout confirmation dialog, ordinary-user admin denial + recovery)
- `06 Dark Mode/` — **31 PNGs** (updated with fresh `18ace5e` dark renders)
- `07 Accessibility/` — **8 PNGs** (`A01`–`A08`, updated with fresh 320px/200% real-font Arabic renders — zero overflows)
- `08 Live Emulator/` — **8 PNGs** (actual connected `Pixel_7` Android emulator captures against local `10.0.2.2:3000` API & Supabase Storage from the earlier `c574961` debug build; labeled distinctly from `18ace5e` widget-rendered evidence — note `08_login_live.png` predates commit `35ea0a0` removing the public admin link, while `18ace5e` unified login is evidenced in `05 New Auth & Recovery/N01–N03` and `test/customer_experience_auth_test.dart`, and rebuilding/re-capturing live phone screenshots is part of Marwan's physical-device walkthrough)
- `09 Reports/`:
  - `Ajerni-Customer-Experience-Full-Comparison.pdf` (`22,680,793` bytes — Cover, TOC, 76 EN/AR comparisons, 12 New Auth/UX showcase, Live Emulator gallery)
  - `Ajerni-Customer-Experience-Executive-Review.pdf` (`13,242,309` bytes — Executive review PDF, visually inspected)

---

## 8. Remaining Acceptance Requirements

1. **Independent Codex review & backend/integration checks:** Review PR #122 (`35ea0a0`..HEAD), confirm server-side authorization boundaries, run connected integration verification against the shared stack, and decide readiness for merge into `dev`.
2. **Physical-device walkthrough (Marwan-owned):** Rebuild & install on physical Android/iOS hardware to test interactive keyboard typing, unified sign-in across tenant/owner/staff accounts, registration & password recovery email codes, native camera/photo picker, native PDF save/reopen, QR verification, Dark/Light/System switching, and TalkBack/VoiceOver.
3. **External non-frontend gates:** Hosted staging verification/backup/load checks, qualified Jordanian legal review of Copilot answers, independent human AI evaluations, permitted individual rental observations dataset, and separate `main` release approval.
