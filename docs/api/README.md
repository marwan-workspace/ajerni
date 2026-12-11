# HTTP API

The NestJS business API uses `/api/v1`, a shared validation pipe, and a structured error envelope. Public listing projections and authenticated workflows are described in the committed [OpenAPI contract](openapi.json). Swagger UI is available at `/api/docs` outside production.

Regenerate the contract with `npm run openapi:export` inside `backend/`. Check the generated diff with the affected mobile repository and link permission, retry, and error evidence in the PR.
