# Ajerni (أجرني)

A Jordan rental app built around a digital rental contract with e-signature: list a property, negotiate offers, verify identity, sign bilingually (Arabic/English), and keep a tamper-evident record of the signed contract.

This repo currently holds **Phase A: a frontend-only Flutter app running on mock data.** There is no backend yet — see [Status](#status) below.

## Status

- ✅ Flutter UI for the full tenant/owner flow: home, listing details, make/counter offers, owner response, identity verification, contract review, sign, signed contract, rentals/status tracking.
- ✅ Arabic and English, with real RTL layout (not mirrored English) and a remembered language choice.
- ✅ Login screen with a **Skip** button (mock, no real auth) and a separate **Admin sign-in** (mock, demo credentials in [`lib/src/data/mock/dev_admin_credentials.dart`](lib/src/data/mock/dev_admin_credentials.dart), dev-only).
- ✅ All data comes from mock repositories behind repository interfaces — no Supabase/Firebase/backend of any kind yet.
- ⏳ Everything backend-related (Supabase project, auth, storage, contract signing/hash logic, notifications, etc.) is deliberately out of scope until the owner approves starting it.

For the full product brief, MVP scope, architecture decisions, and open questions, read [`Ajerni_Handoff.md`](Ajerni_Handoff.md). Build/collaboration rules for this repo are in [`CLAUDE.md`](CLAUDE.md).

## Tech stack

- [Flutter](https://flutter.dev) (Dart SDK `^3.11.0`)
- State management: [Riverpod](https://riverpod.dev)
- Routing: [go_router](https://pub.dev/packages/go_router)
- Localization: `flutter_localizations` with hand-written AR/EN translation files (no hard-coded strings)

## Project structure

```
lib/
  main.dart
  src/
    app.dart                 # App root, theme, localization, routing setup
    core/
      l10n/                  # Translations (en/ar) and locale controller
      providers/              # Riverpod controllers
      router/                 # go_router configuration
      theme/                  # Design tokens: colors, text styles, dimens
      widgets/                 # Shared UI components
    data/
      mock/                   # Mock data and dev-only mock admin credentials
      models/                  # Data models (listing, deal, user, notification, report)
      repositories/            # Repository interfaces + mock implementations
    features/                  # One folder per screen/flow (auth, home, listing, offer, contract, ...)
```

Colors, fonts, and sizes all live in `lib/src/core/theme/` — screens should never hard-code visual values. Design references (PNG mockups and tokens) are in [`design/`](design/), with English screens in `design/screens/en` and Arabic in `design/screens/ar`.

## Getting started

1. Install [Flutter](https://docs.flutter.dev/get-started/install).
2. Install dependencies:
   ```
   flutter pub get
   ```
3. Run the app:
   ```
   flutter run
   ```

## Before committing

```
flutter analyze
flutter test
```

Both should pass before any change is considered done (see [`CLAUDE.md`](CLAUDE.md)).
