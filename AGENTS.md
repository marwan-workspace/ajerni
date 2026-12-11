# Ajerni repository working rules

- Read [the current handoff](AJERNI_HANDOFF.md) before work. `Ajerni_Handoff.md` is historical Phase A material; its FastAPI/mock-only directions are superseded.
- Current architecture: Flutter mobile, NestJS/Fastify `/api/v1`, Supabase Auth/PostgreSQL/RLS/Storage. No web frontend or FastAPI service.
- Agreement flow starts from accepted rental offers and a structured bilingual template. Independent contracts, AI Contract Studio, YOLO and AI negotiation assistance were removed.
- Use **False Listings Detection** for the deterministic, staff-reviewed exact-photo rule; don't call it a trained model. Use **Property History** for the private participant timeline; don't call it AI or share across tenancies without an approved privacy decision.
- Signing, identity/ownership checks and ledger/payment examples are simulations. Use synthetic data only; no live civic calls or real money.
- Preserve branches, tags, PRs and authorship. Never rewrite history or push until GitHub identity and destination are verified. Don't tag features before accepted integration.
- Inspect status before editing. Run the smallest applicable `node tool/verify.mjs` group and `git diff --check`. Don't claim staging, hosted CI, physical-device or real-world AI evidence from local tests.
- Never commit `.env`, `.ajerni-tools/`, Supabase signing/JWT/service keys, private PDFs, emulator state, or personal source material. Essential docs belong in tracked `docs/`; `ajerni documents/` is locally excluded.