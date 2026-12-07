# Ajerni repository guidance

Use the current [README](README.md) and [G1 handoff](docs/engineering/g1-handoff.md) for implementation. The old Phase A handoff preserves original design material.

- Maintain a mobile-only Flutter app, modular NestJS/Fastify business API, and Supabase Auth/PostgreSQL/Storage. Add private Python inference only when an approved AI increment needs it.
- Coordinate Flutter and screen changes with the mobile owners. Preserve design assets, theme tokens, Arabic and English text, and RTL handling.
- Keep preview and production credentials out of the app and Git. Use synthetic datasets for test and demo. Keep server authorization and database RLS aligned.
- Check backend lint, tests, PostgreSQL policies, and OpenAPI drift when changing API or SQL. Run Flutter analysis and tests for mobile changes. Ask before adding packages.
- Keep work on a feature branch. Obtain explicit approval before committing, pushing, or deploying. Review the branch and tag workflow before publishing.
