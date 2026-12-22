# Independent connected review of PR #122 at 542247b

Review branch `fix/75-connected-acceptance`. Awni reference `e42c32e`.
These notes qualify the earlier parity matrix. The screenshots predate the
concurrent customer experience edits. No visual approval has been given.

## Acceptance exceptions

- P1 evidence gap (#76, #77, #78). The English and Arabic pairs below include
  different loading states, signed-out viewers, empty lists and repeated views.
  Do not count these as proof of feature parity. Reproduce the intended state,
  wait for fonts and images, then compare at the same viewport and locale.
- P1 emulator gate (#75). The old live map capture still shows a list. Several
  later files show the Android launcher or an unresponsive app dialog. Capture
  a fresh signed-in walkthrough and diagnose any recurrence with device logs.
- Photo editing (#76). The reviewed owner editor disables removal of already
  uploaded entries during partial retries. The queue test passed. Verify the
  final saved order and native picker on Android.
- P2 fixtures (#76, #82). The local catalog reused cropped sources. Fresh seeds
  now preserve visual source reuse, stop on the first failed slot per gallery
  and reject an unexpected partial gallery. Existing galleries were untouched.
  A staff signal requires exact reuse across different cities. These fixtures
  are unsuitable for independent model evaluation.
- FR-01 (#75). The Android config enables email codes. The original connected
  S02 comparison did not. Test sign-in with a configured build. A late grant
  after logout now gets a local session revocation request. Offline revocation
  is still best effort. Staff access must be checked by the server independently
  of profile labels or navigation.

## Supplied side-by-side captures

Left is the supplied reference, right is the connected candidate. Both
languages were checked at overview scale. The private HTML viewer links
the original full-resolution pairs. No private captures are tracked.

| ID | View | Observation or check |
|---|---|---|
| S01 | Welcome | English hero absent in both captures. Arabic and emulator show the photograph. Recapture after decoding. |
| S02 | Sign in | Recovery and registration absent from the connected comparison. Both are present in the configured emulator capture. Replace the staff entry with one sign-in. |
| S03 | Staff entry | Separate public admin login is being retired. Verify staff access through normal login. |
| S04 | Registration | Both columns show the connected form. Verify original provenance and remove development copy outside local builds. |
| S05 | Password recovery | Request form only. Verify code exchange and password update separately. |
| S06 | Brand reveal | Both show the centered mark. |
| S07 | Tenant home | Original still loading. Connected English photos not decoded. Arabic shows the gallery. |
| S08 | Map | Reference is a list. Connected view shows approximate map. Live map file also shows list. |
| S09 | Owner home | Reference still loading. Check real covers and actions in an authenticated session. |
| S10 | Messages | Reference shows an error and candidate shows a populated conversation. |
| S11 | Notifications | Distinct content and unread controls. Check that messages remain a separate route. |
| S12 | Rentals | Both empty. Active tenancy and expiry need a populated capture. |
| S13 | Prices | Connected valuation form replaces unavailable state. Preserve the insufficient-data warning. |
| S14 | Profile | Different account states. Confirm role-specific menus and notification access. |
| S15 | Copilot sheet | English connected side shows home without the sheet. Arabic candidate duplicates home exactly. |
| S16 | Copilot full | Candidate includes a response. Arabic example contains English text. Check Arabic input and output. |
| S17 | Property details | Original loading. English candidate image missing in capture, Arabic and live gallery populated. |
| S18 | Filters | Additional connected filters and exact amounts. Check inferred filter editing separately. |
| S19 | Conversation | Original error versus populated thread. Confirm viewings, retry and reporting. |
| S20 | Inbox | Original signed out versus populated inbox. Repeat with matching accounts. |
| S21 | Preferences | Original signed out versus settings. Verify saved preferences after restart. |
| S22 | Make offer | Original shows brand splash. Candidate shows form. Retake after navigation. |
| S23 | Owner offer | Candidate shows an empty list. Capture actual incoming offer and actions. |
| S24 | Counteroffer | Candidate shows countered revision and actions, reference empty. Verify both participant roles. |
| S25 | Identity | Candidate signed out. Capture the authorized simulated flow. |
| S26 | Create contract | Original splash. Candidate shows accepted offer. Keep creation tied to accepted offers. |
| S27 | Review contract | Candidate already active. Capture revision and approval before signing. |
| S28 | Sign contract | Same active details as S27. Missing challenge state. |
| S29 | Signed contract | Same active details as S27. Demonstrate PDF and verification actions. |
| S30 | Verify contract | Candidate shows invalid reference. Add a valid record and a local PDF comparison. |
| S31 | My listings | Reference loading. Candidate has inventory. Check owner pictures against public listing. |
| S32 | Create listing | English photo picker restored. Arabic candidate duplicates My listings. Verify the second step, validation and partial upload retry. |
| S33 | Edit profile | Candidate blank. Check prefilled data and available phone editing. |
| S34 | Saved listings | Reference overflow warning. Connected covers visible. Check mixed-language titles for missing glyphs. |
| S35 | Saved searches | Reference signed out. Candidate saved search visible. Confirm reopen and deletion. |
| S36 | Settings | Different notification categories. Verify language, theme and persisted preferences. |
| S37 | Identity simulation | Both signed out. No proof of the actual submission flow. |
| S38 | Administration | Candidate shows queue links. Verify assigned staff, independent appeals and revoked access. |
