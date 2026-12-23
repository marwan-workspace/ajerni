// From repository root: node docs/database/generate.mjs
import { execFileSync } from "node:child_process";
import { readFileSync, readdirSync, writeFileSync } from "node:fs";
import { createHash } from "node:crypto";

const root = "docs/database/";
const read = (p) => readFileSync(p, "utf8").replaceAll("\r\n", "\n");
const write = (file, lines) =>
  writeFileSync(root + file, lines.join("\n").trimEnd() + "\n");
const hash = (s) => createHash("sha256").update(s).digest("hex").slice(0, 12);
const raw = execFileSync(
  "docker",
  [
    "exec",
    "-i",
    "supabase_db_ajerni-local",
    "psql",
    "-XAtq",
    "-v",
    "ON_ERROR_STOP=1",
    "-U",
    "postgres",
  ],
  {
    encoding: "utf8",
    input: read(root + "catalog.sql"),
    maxBuffer: 8 * 1024 * 1024,
  },
);
const {
  tables,
  fields,
  constraints,
  grants,
  policies,
  routines,
  indexes,
  versions,
  triggers,
  enums,
} = JSON.parse(raw);
// Keep physical identifiers consistent with the names in the dictionary.
// SQL API names are compatibility boundaries. Report drift without changing data.
for (const [kind, names] of [
  ["table", tables.map((table) => table.name)],
  ["column", fields.map((column) => column.field)],
  ["routine", routines.map((routine) => routine.name)],
]) {
  for (const name of names) {
    if (!/^[a-z][a-z0-9]*(_[a-z0-9]+)*$/.test(name)) {
      throw Error(`Unexpected ${kind} identifier: ${name}. Expected lower_snake_case.`);
    }
  }
}
const migrations = [
  "schema.sql",
  ...readdirSync("supabase/migrations")
    .filter((f) => /^\d+_.+\.sql$/.test(f))
    .sort()
    .map((f) => "migrations/" + f),
];
if (process.argv.includes("--applied-only"))
  migrations.length = Math.min(migrations.length, versions.length);
if (
  !migrations.every(
    (f, i) => versions[i] === (i ? f.slice(11, 23) : "202612070000"),
  ) ||
  migrations.length !== versions.length
)
  throw Error(
    "Apply the exact repository migration sequence to the disposable stack first.",
  );
const last = versions.at(-1);
const stamp =
  "Local PostgreSQL metadata through migration **" +
  last +
  "** · catalogue fingerprint " +
  hash(raw.trim()) +
  ".";
const domains = {
  authentication: "profiles copilot_budgets",
  listings:
    "market_snapshots properties listing_discovery listing_photo_uploads listing_photos property_favorites favorite_collections favorite_collection_items saved_searches",
  communication: "listing_conversations listing_messages viewing_appointments",
  offers: "rental_offers offer_revisions offer_events",
  agreements:
    "contracts contract_versions contract_version_reviews contract_review_copies agreement_documents signing_challenges signature_events lease_renewal_requests tenancy_activations",
  inspections:
    "inspections inspection_findings inspection_evidence_uploads inspection_photo_results inspection_reviews",
  maintenance:
    "maintenance_requests maintenance_events maintenance_assignments maintenance_photos",
  payments: "rent_charges rent_charge_events simulated_deposit_events",
  moderation:
    "listing_reports listing_report_reviewers listing_report_decisions listing_report_appeals listing_report_appeal_decisions conversation_reports conversation_report_reviewers",
  notifications:
    "notifications notification_preferences lease_expiry_deliveries inbox_devices",
  verification:
    "identity_cases identity_reviewers ownership_cases ownership_reviewers",
};
const purposes = {
  copilot_budgets: "Daily pseudonymous and overall Gemini request counts. No questions or responses.",
  profiles: "Identity, role and verification fields for one Auth user.",
  properties: "Listing details, private address, purpose and availability.",
  listing_discovery:
    "Optional coarse map pin and structured discovery filters.",
  listing_photo_uploads: "Owner upload reservations and quarantine expiry.",
  market_snapshots: "Private aggregate market references and model coefficients.",
  listing_photos: "Ordered, processed gallery derivatives.",
  property_favorites: "Private saved listing membership.",
  favorite_collections: "Named folders for an account’s saved listings.",
  favorite_collection_items:
    "Links favorites to collections without copying listings.",
  saved_searches: "Saved filters and per-search alert choice.",
  listing_conversations: "Owner and inquirer thread scoped to a listing.",
  listing_messages: "Ordered conversation messages with request replay keys.",
  viewing_appointments: "Proposed visits, time bounds and reminder state.",
  rental_offers:
    "Negotiation participants, current terms and accepted revision.",
  offer_revisions: "Historical term proposals by revision.",
  offer_events: "Command results for retry-safe negotiations.",
  contracts:
    "Rental agreement, parties, source revision and current tenancy status.",
  contract_versions: "Immutable rental terms and bilingual preview by version.",
  contract_version_reviews: "Participant decisions tied to an exact version.",
  contract_review_copies: "Frozen reviewed text and content hash.",
  agreement_documents: "Issued private PDF bytes and verification digest.",
  signing_challenges:
    "Local code challenges, issue time and attempt limits.",
  signature_events:
    "Participant consent and simulated confirmation evidence.",
  lease_renewal_requests: "Proposed fixed terms and counterpart response.",
  tenancy_activations:
    "Evidence of a simulated transition to active tenancy.",
  inspections: "Inspection event, summary and agreement association.",
  inspection_findings: "Ordered observations for rooms and items.",
  inspection_evidence_uploads: "Scoped private upload metadata and expiration.",
  inspection_photo_results: "Processing result and private photo derivative.",
  inspection_reviews: "Counterpart acknowledgement or dispute.",
  maintenance_requests: "Participant repair tickets and current schedule.",
  maintenance_events: "Ordered state changes and scheduling notes.",
  maintenance_assignments:
    "Coordinator assignments and expected prior assignment.",
  maintenance_photos: "Private processed evidence for repair requests.",
  rent_charges: "Simulated monthly obligation and due date.",
  rent_charge_events: "Actions against a simulated rent charge.",
  simulated_deposit_events: "Deposit and settlement events expressed in fils.",
  listing_reports: "Reporter-submitted listing concerns and receipt status.",
  listing_report_reviewers: "Explicit moderation assignments and revocation.",
  listing_report_decisions: "Private reviewer action and rationale.",
  listing_report_appeals: "Reporter challenge to a moderation decision.",
  listing_report_appeal_decisions: "Private resolution of an appeal.",
  conversation_reports: "Account and message reports with scoped evidence.",
  conversation_report_reviewers:
    "Explicit access to conversation report review.",
  notifications: "Private inbox records with event deduplication.",
  inbox_devices: "Private opt-in registration and coalesced alert lease per installation.",
  notification_preferences:
    "Account-level choices for eligible reminders and alerts.",
  lease_expiry_deliveries: "Deduplication by contract and lease end date.",
  identity_cases: "Synthetic identity scenario and human decision.",
  identity_reviewers:
    "Assigned simulation reviewers for identity requests.",
  ownership_cases: "Owner-submitted simulation and decision per listing.",
  ownership_reviewers:
    "Assigned simulation reviewers for ownership requests.",
};
const domainsOf = (n) =>
  Object.keys(domains).find((k) => domains[k].split(" ").includes(n));
const named = (arr, t) => arr.filter((x) => x.name === t.name);
const fks = constraints.filter((c) => c.kind === "f");
const same = (arr, b) => arr.every((c) => b.includes(c));
const keyTypes = (t, f) => {
  const markers = [];
  if (
    named(constraints, t).some(
      (c) => c.kind === "p" && c.cols.includes(f.field),
    )
  )
    markers.push("PK");
  if (named(fks, t).some((c) => c.cols.includes(f.field))) markers.push("FK");
  if (
    !markers.includes("PK") &&
    named(indexes, t).some(
      (i) => i.unique_all && i.cols.length === 1 && i.cols[0] === f.field,
    )
  )
    markers.push("UK");
  return markers.join(", ");
};
const tick = String.fromCharCode(96);
const code = (s) =>
  tick + String(s).replaceAll("|", "&#124;").replace(/\s+/g, " ") + tick;
const short = (t) => t.schema + "." + t.name;
const cls = (t, f) =>
  /^(full_name|national_id|phone_number|contact_city|address_line|latitude|longitude|avatar_url)$/.test(
    f.field,
  )
    ? "Personal"
    : /^(code_mac|webp|image_bytes|content_sha256|pdf|photos|evidence|object_path|snapshot_text|rationale|grounds|body|details|note|notes|summary_notes|agreement_preview)$/.test(
          f.field,
        )
      ? "Restricted"
      : /rent|price|deposit|fils|amount/.test(f.field)
        ? "Financial"
        : "Account / operational";
const dictionary = [
  "# Application data dictionary",
  "",
  stamp,
  "",
  fields.length +
    " columns in " +
    tables.length +
    " tables. Classification marks the handling concern at rest. An account or operational field can still identify a participant. Publish only through reviewed projections. See [access matrix](rls-policy-matrix.md) for each table’s grants and policies. Column defaults use the PostgreSQL expression. A dash means no default. Composite and conditional keys are defined below each table.",
];
const security = [
  "# Grants, row security and reviewers",
  "",
  stamp,
  "",
  "## Actor boundaries",
  "",
  "| Actor | Permitted workflow | Scope check |",
  "|---|---|---|",
  "| Visitor | Browse available listings and safe media | Public projection excludes exact location and personal details. |",
  "| Signed-in member | Own profile, saved items, inbox and reports | JWT subject and database identity. |",
  "| Owner | Manage owned listings and respond to offers | Ownership, current state and verified lessor where required. |",
  "| Renter | Negotiate their own terms and request viewings | Bidder or conversation membership. |",
  "| Contract party | Review versions, inspect, request maintenance, see ledger | Agreement parties and eligible status. |",
  "| Reviewer | Review only assigned queues | Separate assignment tables for listing reports, conversation reports and each civic simulation. |",
  "| Administrator | Identity and ownership simulation decisions require assignment too | A role alone does not grant every queue. |",
  "| Server | Narrowly authorized document, media and dispatch operations | Backend only. Service role bypasses RLS, so verify actor and purpose before each privileged operation. |",
  "",
  "## Direct table access",
  "",
  "Actor roles above are application concepts. Owners, renters and staff connect as authenticated. The table below shows schema usage plus direct PostgreSQL grants before RLS. A dash means no direct grant for these operations. Column grants appear in parentheses. When RLS is on and no policy permits an operation, ordinary callers cannot access rows even with a grant. Functions have separate execution privileges below. These are catalogue observations, not tests of business authorization.",
  "",
  "| Table | RLS | anon | authenticated | service_role |",
  "|---|---|---|---|---|",
];
dictionary.push(
  "",
  "## Enumerated values",
  "",
  "Values come from the type catalogue. A stored label does not guarantee an implemented application transition.",
  "",
);
for (const e of enums ?? [])
  dictionary.push("- " + code(e.type) + " — " + e.labels.map(code).join(", "));
for (const t of tables) {
  if (!domainsOf(t.name) || !purposes[t.name])
    throw Error("Map new table " + t.name);
  const family = domainsOf(t.name);
  const id = short(t).replace(".", "");
  const perms = (r) =>
    named(grants, t)
      .filter(
        (g) =>
          g.role === r && g.schema_usage && (g.full_table || g.cols.length),
      )
      .map((g) => g.op + (g.full_table ? "" : " (" + g.cols.join(", ") + ")"))
      .join("<br>") || "—";
  security.push(
    "| [" +
      short(t) +
      "](data-dictionary.md#" +
      id +
      ") | " +
      (t.rls ? (t.forced ? "forced" : "on") : "off") +
      " | " +
      ["anon", "authenticated", "service_role"].map(perms).join(" | ") +
      " |",
  );
  dictionary.push(
    "",
    "## " + short(t),
    "",
    purposes[t.name] +
      " See the [" +
      family +
      " model](" +
      family +
      "-erd.mmd). RLS " +
      (t.rls ? "enabled" : "disabled") +
      ". Direct authenticated grants before RLS — " +
      perms("authenticated") +
      ".",
    "",
    "| Column | SQL type | Nullable | Default / generation | Key | Classification |",
    "|---|---|---|---|---|---|",
  );
  for (const f of named(fields, t))
    dictionary.push(
      "| " +
        [
          code(f.field),
          code(f.type),
          f.required ? "No" : "Yes",
          f.identity_kind
            ? "Identity " + (f.identity_kind === "a" ? "always" : "by default")
            : f.default_sql
              ? code((f.generated_kind ? "Generated " : "") + f.default_sql)
              : "—",
          keyTypes(t, f) || "—",
          cls(t, f),
        ].join(" | ") +
        " |",
    );
  dictionary.push("", "**Constraints, indexes and application triggers**", "");
  for (const g of named(triggers ?? [], t))
    dictionary.push("- " + code(g.definition));
  for (const c of named(constraints, t))
    dictionary.push("- " + code(c.label) + " — " + code(c.definition));
  for (const i of named(indexes, t))
    if (
      !named(constraints, t).some((c) =>
        i.definition.includes("INDEX " + c.label + " "),
      )
    )
      dictionary.push("- " + code(i.definition));
}
write("data-dictionary.md", dictionary);
security.push(
  "",
  "## Row policies",
  "",
  "The following includes Storage bucket and object policies. A missing WITH CHECK inherits USING when applicable. Restrictive predicates must also pass.",
  "",
  "| Relation | Policy | Mode | Role | Operation | USING | WITH CHECK |",
  "|---|---|---|---|---|---|---|",
);
for (const p of policies)
  security.push(
    "| " +
      [
        short({ name: p.tablename, schema: p.schemaname }),
        p.policyname,
        p.permissive,
        p.roles,
        p.cmd,
        p.qual ? code(p.qual) : "—",
        p.with_check ? code(p.with_check) : "—",
      ].join(" | ") +
      " |",
  );
security.push(
  "",
  "## Function entry points",
  "",
  "The caller must have schema usage and EXECUTE. A definer function runs under its owner and may also reject a caller internally. Extension-owned functions are excluded.",
  "",
  "| Signature | Runs as | Roles with execute |",
  "|---|---|---|",
);
for (const r of routines)
  security.push(
    "| " +
      [
        code(short(r) + "(" + r.args + ")"),
        r.definer ? "Definer" : "Invoker",
        r.roles.join(", ") || "—",
      ].join(" | ") +
      " |",
  );
write("rls-policy-matrix.md", security);

const history = [
  "# Migration evidence index",
  "",
  stamp,
  "",
  "The local Supabase ledger contains the baseline and every version below. Each migration depends on the previous cumulative schema. The object column identifies named DDL targets from source, which can include replacements. Review the linked SQL for grants, data changes and indirect dependencies. Fingerprints are the first 12 hex characters of SHA-256 over repository text with LF line endings, not server checksums.",
  "",
  "## Recovery procedure",
  "",
  "Before upgrades, rehearse on a disposable database and preserve the baseline plus private objects together. If a step fails inside a transaction, roll back and inspect the ledger. For an already committed schema, restore the pre-upgrade snapshot into isolation or issue a reviewed forward correction. Reconcile Auth IDs, Storage metadata and protected bytes before cutover. Never edit applied SQL or automate destructive rollback against a shared environment.",
  "",
  "Run " +
    code("node tool/verify.mjs database") +
    " for independent migration, permission and concurrency checks. See [fixtures](../../supabase/tests/) for coverage. A ledger entry alone does not prove acceptance.",
  "",
  "| Version | SQL | Purpose | Requires | DDL targets | File SHA |",
  "|---|---|---|---|---|---|",
];
for (const [i, m] of migrations.entries()) {
  const sql = read("supabase/" + m);
  const title = i
    ? m
        .slice(24, -4)
        .replace(/^g[1-9][ab]?_/, "")
        .replaceAll("_", " ")
    : "Initial schema";
  const objs = [
    ...new Set(
      [
        ...sql
          .replace(/--[^\n]*/g, "")
          .matchAll(
            /\b(?:create(?: or replace)?|alter|drop)\s+(?:unique\s+)?(?:table|function|view|schema|index|policy|trigger|type)(?:\s+if\s+(?:not\s+)?exists)?\s+([a-z0-9_.]+)/gi,
          ),
      ]
        .map((x) => x[1])
        .filter((n) => n !== "if"),
    ),
  ];
  history.push(
    "| " +
      [
        versions[i],
        "[" + m.split("/").at(-1) + "](../../supabase/" + m + ")",
        title,
        versions[i - 1] || "Supabase roles, Auth, Storage and extensions",
        objs.join(", ") || "See SQL",
        code(hash(sql)),
      ].join(" | ") +
      " |",
  );
}
write("migration-index.md", history);
const sets = {
  complete: tables.map((t) => t.name),
  core: "profiles properties rental_offers offer_revisions contracts contract_versions contract_version_reviews inspections maintenance_requests rent_charges".split(
    " ",
  ),
};
const crossDomainViews = {
  administration:
    "listing_report_reviewers conversation_report_reviewers identity_reviewers ownership_reviewers listing_report_decisions listing_report_appeal_decisions",
  "rental-management":
    "contracts tenancy_activations inspections maintenance_requests rent_charges simulated_deposit_events lease_expiry_deliveries lease_renewal_requests",
  intelligence:
    "copilot_budgets market_snapshots listing_discovery listing_photos listing_report_reviewers",
};
for (const [family, s] of Object.entries({ ...domains, ...crossDomainViews })) {
  const selected = s.split(" ").filter((x) => tables.some((t) => t.name === x));
  sets[family] = [
    ...new Set([
      ...selected,
      ...fks
        .filter((c) => selected.includes(c.name) && c.parent_schema !== "auth")
        .map((c) => c.parent),
    ]),
  ];
}
const overview = [
  "# Database model",
  "",
  stamp,
  "",
  "Ajerni joins a public inventory to private rental records. Follow the accepted revision from rental_offers to contracts, then inspect a specific version before following signatures or PDF evidence. Inspections, maintenance and payments refer to the tenancy. Public visibility and database schema names are independent. The internal schema holds restricted operations and supporting records.",
  "",
  "The complete graph includes every application table and every declared foreign key. The smaller core graph contains the main rental path. Each module graph adds direct parent references. External Auth appears as a key-only stub. Platform-managed schemas are outside the application dictionary.",
  "",
  "Crow’s feet mark repeatable references. A circle at the parent allows a missing reference. Unique child references show zero or one child. Dashed lines mean the foreign key is outside the child primary key or only partly in it. See the dictionary for exact PostgreSQL types and composite or partial uniqueness. The compact graphs show keys only. Logical links such as a polymorphic notification resource are intentionally absent.",
  "",
  "| View | Tables plus stubs | Physical links |",
  "|---|---:|---:|",
];
for (const [label, names] of Object.entries(sets)) {
  const links = fks.filter(
    (c) =>
      names.includes(c.name) &&
      (names.includes(c.parent) || c.parent_schema === "auth"),
  );
  const includeUsers = links.some((l) => l.parent_schema === "auth");
  const model = ["erDiagram", "    direction TB"];
  if (includeUsers)
    model.push('    users["auth.users"] {', "        uuid id PK", "    }");
  for (const t of tables.filter((t) => names.includes(t.name))) {
    model.push("    " + t.name + '["' + short(t) + '"] {');
    for (const f of named(fields, t)) {
      const marks = keyTypes(t, f);
      if (!marks && ["complete", "core"].includes(label)) continue;
      const typename = f.type
        .replace("timestamp with time zone", "timestamptz")
        .replace("character varying", "varchar")
        .replaceAll("[]", "_array")
        .replaceAll(/[^A-Za-z0-9_]+/g, "_")
        .replace(/_$/, "");
      model.push(
        "        " + typename + " " + f.field + (marks ? " " + marks : ""),
      );
    }
    model.push("    }");
  }
  for (const l of links) {
    const required = fields
      .filter((f) => f.name === l.name && l.cols.includes(f.field))
      .every((f) => f.required);
    const unique = indexes.some(
      (i) => i.name === l.name && i.unique_all && same(i.cols, l.cols),
    );
    const identifying = constraints.some(
      (k) => k.name === l.name && k.kind === "p" && same(l.cols, k.cols),
    );
    model.push(
      "    " +
        l.parent +
        " " +
        (required ? "||" : "|o") +
        (identifying ? "--" : "..") +
        (unique ? "o|" : "o{") +
        " " +
        l.name +
        ' : "' +
        l.cols.join(" + ") +
        '"',
    );
  }
  write(label + "-erd.mmd", model);
  overview.push(
    "| [" +
      label +
      "](" +
      label +
      "-erd.mmd) | " +
      (names.length + Number(includeUsers)) +
      " | " +
      links.length +
      " |",
  );
  if (label === "complete" && links.length !== fks.length)
    throw Error("Missing external reference");
}
write("database-overview.md", overview);
console.log({
  last,
  tables: tables.length,
  fields: fields.length,
  links: fks.length,
  policies: policies.length,
  routines: routines.length,
  diagrams: Object.keys(sets).length,
});
