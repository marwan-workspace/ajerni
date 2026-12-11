# Jordanian Legal Copilot fixture checkpoint

Run `node --test backend/scripts/gp1-ai/legal-copilot-fixture.test.mjs` from the repository root. This local exercise checks Arabic and English matching, exact excerpts with source version and section, and abstention for unsupported and ambiguous inputs.

The passages are fictional demo examples. The command runs without a model provider and is not connected to a mobile screen. The next increment needs an approved, dated Jordanian corpus and reviewed bilingual evaluation questions. Use separate held-out questions to check retrieval, citations, and abstention. Keep the source-restricted behavior when the feature is added to the application.
