import { readFileSync, readdirSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { join, sep } from "node:path";

// Use the compiler already pinned by backend/package-lock.json.
const ts = createRequire(
  new URL("../../backend/package.json", import.meta.url),
)("typescript");
const root = fileURLToPath(new URL("../../backend/src/", import.meta.url));
const openapi = JSON.parse(
  readFileSync(new URL("openapi.json", import.meta.url), "utf8"),
);
const output = new URL("endpoint-inventory.md", import.meta.url);
const methods = [
  "get",
  "post",
  "put",
  "patch",
  "delete",
  "head",
  "options",
  "trace",
];
const inline = (text) => "\x60" + text.replaceAll("|", "\\|") + "\x60";

function decorators(node, source) {
  return (ts.getDecorators(node) ?? [])
    .map((d) => d.expression)
    .filter(ts.isCallExpression)
    .map((call) => ({
      name: call.expression.getText(source),
      args: call.arguments.map((a) =>
        ts.isStringLiteral(a) ? a.text : a.getText(source),
      ),
    }));
}

// Only direct class/method decorators are evidence for this static check.
function scanControllers() {
  const found = new Map();
  for (const file of readdirSync(root, { recursive: true })
    .filter((f) => f.endsWith(".controller.ts"))
    .sort()) {
    const source = ts.createSourceFile(
      file,
      readFileSync(join(root, file), "utf8"),
      ts.ScriptTarget.Latest,
      true,
    );
    for (const cls of source.statements.filter(ts.isClassDeclaration)) {
      const base = decorators(cls, source);
      if (!base.some((d) => d.name === "Controller")) continue;
      for (const method of cls.members.filter(ts.isMethodDeclaration)) {
        const annotations = decorators(method, source);
        const route = annotations.find((d) =>
          methods.includes(d.name.toLowerCase()),
        );
        if (!route) continue;
        const id = cls.name.text + "_" + method.name.getText(source);
        if (found.has(id)) throw Error("Duplicate handler " + id);
        const all = base.concat(annotations);
        found.set(id, {
          method: route.name.toLowerCase(),
          link: "../../backend/src/" + file.split(sep).join("/"),
          guarded: all.some(
            (d) =>
              d.name === "UseGuards" && d.args.includes("SupabaseAuthGuard"),
          ),
          noStore: annotations.some(
            (d) =>
              d.name === "Header" &&
              d.args[0]?.toLowerCase() === "cache-control" &&
              d.args[1] === "no-store",
          ),
        });
      }
    }
  }
  return found;
}
function schemaName(schema) {
  if (!schema) return "unspecified";
  if (schema.$ref) return schema.$ref.split("/").at(-1);
  if (schema.items) return schemaName(schema.items) + "[]";
  return schema.format ?? schema.type ?? "inline";
}
function content(body) {
  return Object.entries(body?.content ?? {})
    .map(([mime, value]) =>
      inline(mime === "application/json" ? schemaName(value.schema) : mime),
    )
    .join(", ");
}
function collect() {
  const handlers = scanControllers();
  const rows = [];
  for (const path of Object.keys(openapi.paths).sort()) {
    const item = openapi.paths[path];
    for (const method of methods) {
      const op = item[method];
      if (!op) continue;
      const id = op.operationId;
      const handler = handlers.get(id);
      if (!handler || handler.method !== method)
        throw Error("Unmatched operation " + id);
      handlers.delete(id);
      const security = op.security ?? openapi.security ?? [];
      const bearer = security.length === 1 && Array.isArray(security[0].bearer);
      if ((security.length && !bearer) || handler.guarded !== bearer)
        throw Error("Review security declaration for " + id);
      const params = [...(item.parameters ?? []), ...(op.parameters ?? [])];
      const key = params.some(
        (p) =>
          p.in === "header" &&
          p.name.toLowerCase() === "idempotency-key" &&
          p.required,
      );
      const responses = Object.entries(op.responses);
      const success = responses.filter(([code]) => code.startsWith("2"));
      if (!success.length) throw Error("Missing success response for " + id);
      rows.push({
        id,
        path,
        method,
        bearer,
        key,
        ...handler,
        tag: op.tags?.[0] ?? "Other",
        inputs:
          [
            content(op.requestBody),
            ...params
              .filter((p) => p.in === "query")
              .map((p) => inline(p.name) + (p.required ? "*" : "")),
          ]
            .filter(Boolean)
            .join(", ") || "—",
        success: success
          .map(
            ([code, r]) =>
              code +
              " " +
              (content(r) || (code === "204" ? "no body" : "unspecified")),
          )
          .join(", "),
        errors: responses
          .filter(([code]) => /^[45]/.test(code))
          .map(([code]) => code),
      });
    }
  }
  if (handlers.size)
    throw Error("Undocumented handlers: " + [...handlers.keys()].join(", "));
  return rows;
}

const rows = collect();
const groups = [...new Set(rows.map((r) => r.tag))].sort();
const auth = rows.filter((r) => r.bearer);
const reads = auth.filter((r) => r.method === "get");
const lines = [
  "# HTTP endpoint inventory",
  "",
  "Rebuild from the repository root with " +
    inline("node docs/api/inventory.mjs") +
    ". Run with " +
    inline("--check") +
    " to detect drift. The [OpenAPI contract](openapi.json) supplies the routes, inputs and response declarations. Links open the corresponding controller source.",
  "",
  "## Scope and checks",
  "",
  "- " +
    rows.length +
    " operations across " +
    Object.keys(openapi.paths).length +
    " paths and " +
    groups.length +
    " groups.",
  "- " +
    auth.length +
    " operations declare bearer authentication and have a matching direct Supabase guard. " +
    auth.filter((r) => r.errors.includes("401")).length +
    " document a 401 response. The remaining " +
    (rows.length - auth.length) +
    " routes require no bearer token in the contract.",
  "- " +
    reads.filter((r) => r.noStore).length +
    " of " +
    reads.length +
    " authenticated GET handlers declare a no-store header. A dash in the cache column means no direct no-store decorator was found.",
  "- " +
    rows.filter((r) => r.key).length +
    " operations declare a required Idempotency-Key header. Actual replay behavior requires separate database or integration tests.",
  "- " +
    rows.filter((r) => r.success.includes("unspecified")).length +
    " operations have a success status without a declared payload schema, excluding 204 responses.",
  "",
  "The [authentication test](../../backend/test/auth-boundaries.e2e-spec.ts) sends requests without credentials to private handlers in an isolated application. The [health tests](../../backend/test/health.e2e-spec.ts) simulate dependency failures. These checks do not establish successful business flows, role permissions or cross-account isolation. Consult the [permission matrix](../database/rls-policy-matrix.md) and [testing guide](../testing/README.md) for those separate checks.",
  "",
  "## Routes without a bearer token",
  "",
  ...rows
    .filter((r) => !r.bearer)
    .map((r) => "- " + inline(r.method.toUpperCase() + " " + r.path)),
  "",
  "Public listing reads are limited to published projections. The simulation verifier requires the local signing configuration. Its HTML supports digest comparison, while agreement downloads require participant access. The health endpoints report process and public data API state separately.",
  "",
  "## Reading the tables",
  "",
  "The input column lists the JSON body type and query names. An asterisk marks a required query parameter. Braces in paths indicate path parameters. The key column marks the required idempotency header. Error codes include globally declared responses and do not imply every status is reachable for every operation.",
  "",
];
for (const tag of groups) {
  lines.push(
    "### " + tag,
    "",
    "| Method | Path and handler | Auth | Input | Key | Success | Errors | Cache |",
    "| --- | --- | --- | --- | --- | --- | --- | --- |",
  );
  for (const r of rows.filter((r) => r.tag === tag)) {
    lines.push(
      "| " +
        [
          r.method.toUpperCase(),
          inline(r.path) + "<br>[" + r.id + "](" + r.link + ")",
          r.bearer ? "Bearer" : "Public",
          r.inputs,
          r.key ? "Yes" : "—",
          r.success,
          r.errors.join(", ") || "—",
          r.noStore ? "no-store" : "—",
        ].join(" | ") +
        " |",
    );
  }
  lines.push("");
}
const markdown = lines.join("\n");
if (process.argv.includes("--check")) {
  if (readFileSync(output, "utf8").replaceAll("\r\n", "\n") !== markdown)
    throw Error("Rebuild docs/api/endpoint-inventory.md");
} else writeFileSync(output, markdown);
console.log(lines.slice(6, 11).join("\n"));
