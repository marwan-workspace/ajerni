# How to start

1. Create the Flutter project: Android Studio → File → New → New Flutter Project (SDK `C:\flutter`, name `ajerni_app`, org `com.ajerni`), or in Command Prompt: `flutter create --org com.ajerni ajerni_app`. Run it once on the emulator to check the setup.
2. Unzip this folder's contents into the project root (next to `pubspec.yaml`): `CLAUDE.md`, `Ajerni_Handoff.md`, `design/`.
3. Open the project in Android Studio. In the Terminal tab run `claude`.
4. First message to Claude Code:

   Read CLAUDE.md and Ajerni_Handoff.md. Phase A: frontend only, mock data, no backend. Start with the theme from design/DESIGN_TOKENS.md, the Arabic/English setup with real RTL, then the login screen with Skip and the separate admin sign-in. Build each screen to match its PNG in design/screens. Ask me before adding packages.

5. Build order after that: Home → Details → MakeOffer → Owner → Counter → Verify → Review → Sign → Signed → Rentals, then the screens that have no design yet (see handoff section 4).
