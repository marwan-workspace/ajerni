# Ajerni repository layout

| Path | Use |
| --- | --- |
| `lib/src/features/` | Flutter screens and feature UI. Keep navigation in `lib/src/core/router/` and Arabic and English strings in `lib/src/core/l10n/`. |
| `lib/src/data/` | Domain models, connected repositories, and mock repositories used by the UI or tests. |
| `backend/src/` | NestJS modules grouped by domain. Shared JWT verification, data access, and HTTP configuration live in `auth/`, `supabase/`, and `http/` inside it. |
| `supabase/` | Base schema and ordered migrations. `tests/` holds fixture SQL, permission and concurrency checks. `operations/` holds operational SQL, including reminder schedules. |
| `test/` and `backend/test/` | Flutter tests and NestJS HTTP tests. Backend unit tests sit beside their source files. |
| `tool/` and `backend/scripts/` | Repository-wide verification and design utilities in `tool/`. Local backend lifecycle, smoke tests, and maintenance scripts in `backend/scripts/`. |
| `assets/` and `design/` | Runtime asset sources, icon-generation inputs, and design references. Flutter bundles the runtime images explicitly listed in `pubspec.yaml`. |
| `docs/api/` and `docs/engineering/` | Versioned OpenAPI and developer runbooks. Start with the [local checks](local-ci.md) and the [feature version catalog](feature-versions.md). |
| `ajerni documents/` | Private graduation material, review PDFs, engineering handoffs, and repository snapshots in the Desktop checkout. |

Android and iOS are the shipping targets. The unused desktop and web directories were removed on 25 December 2026; `flutter create .` recreates them. The original design references are in `design/` and the [Phase A handoff](../../Ajerni_Handoff.md).

The original Phase A ZIP is a historical snapshot. Its tracked contents can be recovered from the initial Git revision at `1924f92:lib/ajerni_start/Ajerni_Start.zip`. The Desktop checkout also has a private copy under `ajerni documents/repository snapshots/`.
