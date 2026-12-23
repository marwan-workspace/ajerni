# Ajerni repository working rules

See the [V3 execution record](docs/engineering/v3-execution-state.md) for the 17 December baseline, active work and verification gates. Earlier checkpoints below are historical.

- Read [the current handoff](AJERNI_HANDOFF.md) before work. `Ajerni_Handoff.md` is historical Phase A material; its FastAPI/mock-only directions are superseded.
- Current architecture: Flutter mobile, NestJS/Fastify `/api/v1`, Supabase Auth/PostgreSQL/RLS/Storage. No web frontend or FastAPI service.
- Agreement flow starts from accepted rental offers and a structured bilingual template. Independent contracts, AI Contract Studio, YOLO and AI negotiation assistance were removed.
- Use **False Listings Detection** for the deterministic, staff-reviewed exact-photo rule; don't call it a trained model. Use **Property History** for the private participant timeline; don't call it AI or share across tenancies without an approved privacy decision.
- Signing, identity/ownership checks and ledger/payment examples are simulations. Use synthetic data only; no live civic calls or real money.
- Preserve branches, tags, PRs and authorship. Never rewrite history or push until GitHub identity and destination are verified. Don't tag features before accepted integration.
- Inspect status before editing. Run the smallest applicable `node tool/verify.mjs` group and `git diff --check`. Don't claim staging, hosted CI, physical-device or real-world AI evidence from local tests.
- Never commit `.env`, `.ajerni-tools/`, Supabase signing/JWT/service keys, private PDFs, emulator state, or personal source material. Essential docs belong in tracked `docs/`; `ajerni documents/` is locally excluded.
- PR #84 merged into dev. Read the [integration record](docs/engineering/execution-state.md), the [feature matrix](docs/engineering/feature-status-matrix.md) and the [Pixel setup](docs/engineering/gp1-rehearsal.md) before resuming. The local SDK may be visible under a Windows short name. Analyze lib, test and tool together.

## Review and verification

1. Read [project status](PROJECT_STATUS.md), the [requirements matrix](docs/requirements/traceability.md), [CONTRIBUTING.md](CONTRIBUTING.md), and any narrower AGENTS.md before changing the application.
2. Use an existing tracking issue or create one when authorized. Record requirement IDs, acceptance criteria, and dependencies. Start an issue-linked short-lived branch from current `dev`. Use a draft PR when hosted checks or external acceptance remain pending.
3. Preserve Arabic and English flows, RTL, participant authorization, private data boundaries, and existing app entry points. Use synthetic fixtures. Verify and preserve the configured contributor identity. Ask the maintainer to approve history rewrites, deletions, merges, deployment and changes to published tags when required by the active brief.
4. Run the test suite that covers the changed behavior. For API or SQL, cover permissions, retries and migrations where applicable and regenerate OpenAPI when the contract changes. For Flutter, run the relevant widget and integration tests. Record each necessary hosted, device or staging gate and its actual result.
5. Follow the [definition of done](CONTRIBUTING.md#definition-of-done). Update the requirements matrix or linked issue when scope, status, dependencies, or release milestones change. Use [release guidance](docs/releases/README.md) for tags and notes.
6. Report the branch, issue, PR, commits, checks, and next blocker. Keep local passes, hosted passes, and planned acceptance identifiable in the evidence. Record workstream ownership without changing Git authorship.
