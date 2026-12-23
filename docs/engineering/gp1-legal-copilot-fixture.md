# Jordanian Legal Copilot fixture checkpoint

Run `node --test backend/scripts/gp1-ai/legal-copilot-fixture.test.mjs` from the repository root. This local exercise checks Arabic and English matching, exact excerpts with source version and section, and abstention for unsupported and ambiguous inputs.

Open Account → Legal Copilot · Fictional simulation in a connected Flutter debug build using the local HTTP API (localhost, 127.0.0.1 or Android emulator alias 10.0.2.2). Tap the example question and Find a passage. Try an unrelated question to check abstention. The app selects Arabic for questions with Arabic letters. Keep all questions synthetic.

The signed-in `POST /api/v1/sample-copilot/lookup` route accepts `language` (ar or en) and a nonblank `question` of at most 240 characters. It requires development mode and the disposable Supabase origin. No provider call, uploaded document, profile content or conversation storage is involved. Include `backend/scripts/gp1-ai/legal-copilot-fixture.mjs` with the compiled backend for this local demo.

The [handbook](../../backend/src/legal-copilot/simulated-handbook.ts) contains three bilingual sections. Its source ID is `fictional-demo-handbook`, edition `fixture-1`. Each section supplies one normalized passage per language. Source text was written for this exercise and has no external publication or legal review. The existing deterministic algorithm requires at least two distinct terms and half the query terms, then abstains on tied best scores. The result is an excerpt with section and edition. Lexical overlap can retrieve an unrelated passage.

Run `npm --prefix backend test -- --runInBand src/legal-copilot/simulated-copilot.controller.spec.ts` and `flutter test --no-pub test/simulated_verification_test.dart`. See [evaluation](gp1-intelligence-evaluation.md). Real-world guidance stays disabled. Marwan and Bushra need to approve a dated corpus, authoritative URLs, provision mappings, expert-reviewed bilingual questions and release criteria before any real source integration.
