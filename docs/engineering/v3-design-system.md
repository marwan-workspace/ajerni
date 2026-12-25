# Connected mobile design reference

Reviewed 18 December 2026 for FR-01, FR-05–10, FR-13, FR-17 and FR-28. This is the implemented Flutter design at the V3 review checkpoint. Use the [connected rollout notes](v3-connected.md) for service dependencies and the [execution record](v3-execution-state.md) for verification status.

## Identity and tokens

The [wordmark](../../lib/src/core/widgets/ajerni_logo.dart) uses the existing bilingual vector. It appears at 72 logical pixels wide on the regular discovery header and 94 or 134 on sign-in, depending on available height. The welcome photograph is decorative. It must never represent a listing or substitute for an owner-supplied cover.

| Role | Light | Dark |
| --- | --- | --- |
| Primary | `#23402F` forest green | `#A6D9B8` |
| Page | `#FFFFFF` | `#101814` |
| Surface | `#FFFFFF` | `#17221D` |
| Navigation indicator | `#DFEEE4` | Material scheme |
| Text and separators | Brand main `#1F2A24`, muted `#5E5A4E`, border `#E3E3E0` | Prefer scheme foreground and outline roles |
| Error | `#B3261E` | Material error role |

Use [AppTheme](../../lib/src/core/theme/app_theme.dart) and [AppColors](../../lib/src/core/theme/app_colors.dart). The connected app follows system brightness. Both themes derive remaining roles from the forest seed. Legacy names can mislead. The light `sand` token is white and `rust` resolves to the same green as primary. Keep text labels alongside color for status and failures.

[Type styles](../../lib/src/core/theme/app_text_styles.dart) select DM Sans for English and IBM Plex Sans Arabic for Arabic. Light app-bar titles use 18 at weight 600. The shared scale includes body 15/400, small 14/400, section headings 18/700 and price styles 24/700 and 32/700. Connected surfaces also use Material text roles. For example the welcome heading uses `headlineSmall`, weight 700 and line height 1.25.

[Dimensions](../../lib/src/core/theme/app_dimens.dart) use logical pixels. The measurements below distinguish shared defaults from local choices.

| Component | Implemented behavior |
| --- | --- |
| Layout | Standard inset 20. Discovery has 16 side insets, a maximum content width of 1080, two columns from 760 and a 16 gutter. |
| Cards | Listing radius 20. Contract and offer summary radius 18, inner spacing 16. Use subtle borders and low surfaces. |
| Controls | Shared minimum touch target 48. Light elevated buttons have a 52 minimum height and 26 radius. The sign-in filled button has a 50 minimum height. |
| Inputs | Light field radius 16 and padding 18 horizontal by 14 vertical. Focus border 1.5. Dark field radius 14. |
| Navigation | Height 68 and elevation zero. Below width 380 or when a 12-point label scales above 14, visual labels hide. Check spoken destination names in both languages. |
| Motion | The [application](../../lib/src/app.dart) changes locale between fade-out and fade-in using a 140 ms animation controller. |

## Navigation and session behavior

The [router](../../lib/src/core/router/app_router.dart) starts connected sessions at `/browse`. Without an API, the historical fixture router requires an explicit debug opt-in. Unconfigured normal builds show an unavailable state. Keep fixture credentials and data outside connected screens.

| Destination | Interaction contract |
| --- | --- |
| Home | Welcome, search, list or map, saved listings for a signed-in profile and management access for eligible owners. |
| Explore | Shares the Home result set and draft. Exposes detailed search controls. Suggesting filters lets the user review them before applying a query. |
| Messages | Opens participant conversations. Rows use a display ordinal and start time when available. Message bubbles include a local timestamp. An uncertain send keeps the original submission for retry. |
| My rentals | Opens My contracts. Status, exact rent and dates identify an agreement. Select a version before reviewing. Active agreements expose participant services. Signing and payment workflows remain simulations. |
| Profile | Account entry, saved activity, offers, property tools and trust workflows. The local legal pilot has one customer entry. Staff action visibility never substitutes for backend checks. |

The [shell](https://github.com/marwan-workspace/ajerni/blob/53099d0b0918/lib/src/core/widgets/connected_shell.dart) mounts private destinations on demand. API-only setups without account configuration show Home and Explore. Guests selecting Messages or My rentals go to Profile. Leaving an unfinished sign-in removes the form. On actor change the shell clears the retained message and contract tabs. Back from a secondary tab returns to Home. Existing account and detail links still work outside the tab roots.

## Connected components

- [Discovery](https://github.com/marwan-workspace/ajerni/blob/ed17226c09af/lib/src/features/listing/public_discovery_screen.dart) uses a lazy list and explicit pagination. The welcome image decodes at width 800 with a directional dark overlay. When a 24-point heading scales to at least 32, the text can use the full width. A [listing card](https://github.com/marwan-workspace/ajerni/blob/f43d0311e2a4/lib/src/features/listing/public_listing_card.dart) uses the processed cover when available and a location strip otherwise. Never infer verification or popularity from media.
- The [offline map](https://github.com/marwan-workspace/ajerni/blob/2acabade750c/lib/src/features/listing/listing_area_map.dart) draws the Natural Earth outline with city labels, distance scale and an inset when zoomed. Public markers must be in range and on the approximate 0.02-degree grid. A single marker favors monthly rent when available. A cluster opens a scrollable chooser. This is schematic geography with no road or address lookup.
- The [owner flow](https://github.com/marwan-workspace/ajerni/blob/5ae7e3584bc2/lib/src/features/listing/connected_owner_listings_screen.dart) separates details from pricing, preserves fields between steps and presents a review before publication. Keep the private street address out of the public preview. If creation is uncertain, reconcile the existing draft before trying again.
- [Offer summaries](https://github.com/marwan-workspace/ajerni/blob/c57496149d06/lib/src/features/offer/connected_rental_offers_screen.dart) show direction, ordinal, status and revision. Opening a record retrieves the terms. [Contract summaries](https://github.com/marwan-workspace/ajerni/blob/e06c141a684b/lib/src/features/contract/connected_contracts_screen.dart) prioritize price and dates. Technical verification data is expandable. Ordinals identify rows only within the current ordering.
- [Account entry](https://github.com/marwan-workspace/ajerni/blob/f43d0311e2a4/lib/src/features/auth/connected_account_screen.dart) groups credential autofill and provides localized reveal and hide controls. [Messaging](https://github.com/marwan-workspace/ajerni/blob/c57496149d06/lib/src/features/communication/connected_messages_screen.dart) keeps the composer mounted as the keyboard opens. Keep failures actionable, avoid raw service responses and clear inaccessible content when authorization changes.

## Bilingual and visual review

Use matching [English](../../lib/src/core/l10n/translations_en.dart) and [Arabic](../../lib/src/core/l10n/translations_ar.dart) keys. Respect reading direction for navigation, padding and the welcome overlay. Geographic east and west stay fixed. Preserve exact JOD strings, isolate numeric runs in mixed script, and use the [local timestamp helper](https://github.com/marwan-workspace/ajerni/blob/b551ddd5ff49/lib/src/core/l10n/connected_time.dart) for message times.

The private screenshot directory is `ajerni documents/V3 Overhaul/11 Screenshots/`. Keep these local. The following observations describe individual captures from different builds.

| Captures | Observation and next check |
| --- | --- |
| `before`, `06-home`, `07-rtl` | The initial filter panel recedes behind explicit controls. Both directions show the five destinations and a listing in the first viewport. Verify a real processed cover and long bilingual titles separately. |
| `09-map`, `15-amman`, `22-cluster` | The country cluster splits into three groups around Amman. The chooser exposes titles, locations and prices. The earlier national marker partially covers the city label. The subsequent fix positions labels around marker bounds. Recheck on device. |
| `11-renter`, `12-rentals`, `16-active`, `17-services` | Grouped profile actions, agreement summaries, version review and service links are visible. Two agreements with the same rent and dates still need property context. |
| `10-account`, `13-messages`, `20-offers` | Earlier captures predate sign-in branding and the replacements for technical identifiers. See the later captures below. |
| `18-valuation`, `19-copilot`, `21-saved` | Research disclosure, legal scope, privacy guidance and an empty shortlist are visible. These captures establish presentation only. |

### Pixel 7 follow-up on 18 December

The private captures `24-running` through `30-chat` show the unavailable API state, successful retry, branded sign-in, session restoration and revised offer and message lists. The current lists avoid raw identifiers. They still need more property context when users have several similar offers. Captures `31-large` and `32-large-ar` show the dark header, controls and mirrored navigation at 200% system font scale. The labels below navigation icons collapse at that size.

After the map fix, `33-final-home` through `37-amman` show the restored Arabic home, legible Amman label in both directions and ten listings grouped into three selectable clusters. Captures `38-logout` through `45-amenities` show the account change, the owner entry point and the two-step draft editor with its separate post-save actions. These are synthetic emulator observations. Retain all captures outside Git.

## Regression and remaining acceptance

Run `node tool/verify.mjs mobile` and follow the [demo guide](gp1-rehearsal.md) for the separate connected rehearsal. Focused coverage includes [shell state](https://github.com/marwan-workspace/ajerni/blob/7a431bbca83a/test/connected_shell_test.dart), [sign-in safeguards](https://github.com/marwan-workspace/ajerni/blob/3f43eb8d6a5b/test/connected_sign_in_test.dart), [discovery](https://github.com/marwan-workspace/ajerni/blob/7a431bbca83a/test/public_discovery_test.dart), [map privacy and zoom](https://github.com/marwan-workspace/ajerni/blob/4eee3638da8a/test/offline_listing_map_test.dart), [owner drafts](https://github.com/marwan-workspace/ajerni/blob/3f43eb8d6a5b/test/owner_draft_flow_test.dart), [message retry and keyboard](https://github.com/marwan-workspace/ajerni/blob/7a431bbca83a/test/listing_messages_test.dart), [offer summaries](https://github.com/marwan-workspace/ajerni/blob/ff006786e846/test/connected_offer_summary_test.dart) and [agreement summaries](https://github.com/marwan-workspace/ajerni/blob/59c454d61207/test/connected_contracts_dashboard_test.dart).

The [public pin predicate](https://github.com/marwan-workspace/ajerni/blob/7d2b4c9ff1ce/lib/src/data/repositories/public_listings_repository.dart) now gates coverage, marker eligibility and the detail map. The regression mixes two valid pins, one missing pin, one off-grid pin and one out-of-range pin. The caption counts two of five loaded listings, independent of the current zoom. Marker and city label bounds are checked at normal and doubled text size near Amman. A crowded viewport may still force a label back to its default position.

Before acceptance, repeat the main journeys in Arabic and English at 320 logical pixels and 200% text, then on a larger phone and a wide layout. Inspect light and dark appearances, long titles, empty results, failed photo loads, keyboard resizing and account changes. Confirm focus order, icon labels, status announcements and touch targets with TalkBack and VoiceOver. Verify native autofill, photo access, PDF save and QR scanning on hardware. Widget tests and individual screenshots provide partial evidence. Complete device, accessibility and hosted acceptance remain open.

## Negotiation and agreement details

Reserve room for the conversation actions when the title wraps. Confirm favorites only after a successful participant write or read, and clear feedback on account change. Private captures 88, 94 and 98 show the updated conversation, confirmed favorite and collection. Captures 109 and 116 show the participant list before and after correcting a stale one-fils difference.

Offer entry separates the property title from the monthly amount. [Negotiation tests](https://github.com/marwan-workspace/ajerni/blob/9fa9be88b6f7/test/connected_negotiation_layout_test.dart) exercise wrap and reachability in Arabic and English at 320 logical pixels and double text size. Use past tense for recorded decisions. [Revision tests](https://github.com/marwan-workspace/ajerni/blob/59c454d61207/test/connected_contracts_dashboard_test.dart) switch from the current terms to history and back for both a draft and an active lease. Earlier dates and rent remain visible without offering review, proposed edits or renewal against a different version.
