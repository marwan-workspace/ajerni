# Ajerni (أجرني) Flutter app

Read `Ajerni_Handoff.md` first. It is the full brief. Key rules:

1. **MVP only** (handoff section 3). No Phase 2, no YOLO, no RAG, no payments or escrow.
2. **Frontend only for now.** Mock data through repository interfaces. **Do not add Supabase, Firebase or any backend** until the owner says so.
3. **Match the design** in `design/screens/en` and `design/screens/ar`, using `design/DESIGN_TOKENS.md`. All colors, fonts and sizes live in one theme file; no hard-coded values in screens.
4. **Arabic and English** from the start: real RTL, all text in translation files, language switch remembered.
5. **Login screen with a Skip button.** No real auth. A separate "Admin sign in" (email and password, mock) with the demo credentials in the handoff, stored only in a dev-only mock file.
6. Use the `apple-hig-design` skill for UX and the open-source taste skill for polish, but the Ajerni screens win where they differ.
7. Run `flutter analyze` and `flutter test` before saying something is done. Ask before adding packages. Never invent facts: if something is missing, ask the owner.
8. Do not commit or push unless asked.
