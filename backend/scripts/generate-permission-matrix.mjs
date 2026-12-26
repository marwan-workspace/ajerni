// Generates docs/api/endpoint-permission-matrix.md directly from docs/api/openapi.json
// and the latest live verify-endpoint-permissions.mjs JSON output so every single
// operation is reconciled individually without conflating group coverage
// with per-operation coverage.
import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';

const repoRoot = resolve(import.meta.dirname, '..', '..');
const openapi = JSON.parse(
  readFileSync(resolve(repoRoot, 'docs/api/openapi.json'), 'utf8'),
);

const l3Path = process.argv[2];
if (!l3Path) {
  throw new Error('Usage: node backend/scripts/generate-permission-matrix.mjs <l3-results.json>');
}
const l3 = JSON.parse(readFileSync(l3Path, 'utf8'));
const l3Success = new Set(l3.authorizedSuccessOps ?? []);
const l3Denied = new Set(l3.roleOrOutsiderDeniedOps ?? []);
const l3Invalid = new Set(l3.invalidInputOps ?? []);

const anonymous = new Set(l3.liveUnauthOps ?? []);
const isolated = new Set(l3.isolatedOps ?? []);
const utilities = new Set(l3.utilityOps ?? []);

const l2AuthOps = new Set([
  'GET /api/v1/contracts/{id}/property-history',
  'GET /api/v1/properties/mine/{id}/specs',
  'PUT /api/v1/properties/mine/{id}/specs',
]);
const l2PublicOps = new Set([
  'GET /api/v1/properties/{id}',
  'GET /api/v1/properties',
]);

// Map OpenAPI tag -> real PostgreSQL 18 SQL RLS test file(s) in supabase/tests/
const sqlByTag = {
  Health: 'N/A (public probe)',
  Properties: '`g1-listings.sql`, `g1-owned-listing-lifecycle.sql`, `g6-map-discovery.sql`, `g6-discovery-search-predicates.sql`',
  'Listing photos': '`g6-listing-photo-quarantine.sql`, `g6-processed-listing-photos.sql`',
  Profiles: '`g1-self-profile-provision.sql`, `g1-self-profile-editing.sql`, `g1-private-profile-details.sql`',
  Favorites: '`g6-saved-listings.sql`, `g6-favorite-collections.sql`',
  'Saved searches': '`g6-saved-searches.sql`, `g6-saved-search-alerts.sql`',
  Conversations: '`g2a-messaging.sql`, `g2a-message-rate-limit.sql`',
  Viewings: '`g2a-viewings.sql`, `g2b-viewing-reminders.sql`',
  Offers: '`g2a-offers.sql`',
  Contracts: '`g2b-contract-drafts.sql`, `g2b-contract-reviews.sql`, `g5-lease-renewal-requests.sql`, `gp1-reviewer-and-history-boundaries.sql`',
  'Agreement signing (simulation)': '`g2b-contract-reviews.sql`, `g5-simulated-tenancy.sql`',
  Inspections: '`g2b-inspections.sql`, `g2b-inspection-evidence.sql`, `g2b-inspection-reviews.sql`',
  Maintenance: '`g5-maintenance-requests.sql`',
  'Simulated rent ledger': '`g5-simulated-rent-ledger.sql`',
  'Simulated deposit ledger': '`g5-simulated-deposit-ledger.sql`',
  Notifications: '`gp1-inbox-delivery.sql`, `g2b-notifications.sql`, `g2b-inbox-preferences.sql`, `g2b-mark-inbox-read.sql`, `g5-lease-expiry-reminders.sql`',
  'Listing reports': '`g3-listing-report-review.sql`, `g3-listing-report-appeals.sql`',
  'Listing report moderation': '`g3-listing-report-review.sql`, `g3-false-listing-signals.sql`, `gp1-reviewer-and-history-boundaries.sql`',
  'Conversation reports': '`g3-conversation-reports.sql`',
  'Local identity simulation': '`g3-simulated-identity-review.sql`',
  'Local ownership simulation': '`g3-simulated-ownership-review.sql`',
  'Amman apartment asking prices': '`gp1-market-snapshots.sql`',
  'Jordan rental information pilot': '`gp1-copilot-limits.sql`',
  'Fictional source lookup': 'Stateless fictional fixture (`simulated-copilot.controller.spec.ts`)',
};

const rows = [];
for (const [path, methods] of Object.entries(openapi.paths)) {
  for (const [method, spec] of Object.entries(methods)) {
    const upper = method.toUpperCase();
    const key = `${upper} ${path}`;
    const tag = spec.tags?.[0] ?? 'Other';
    const isBearer = Array.isArray(spec.security) && spec.security.length > 0;
    const hasSuccess = l3Success.has(key);
    const hasDenied = l3Denied.has(key);
    const hasInvalid = l3Invalid.has(key);

    const l1 = isBearer ? '401 anon + invalid JWT' : 'Public (200)';
    const l2 = l2AuthOps.has(key)
      ? 'Mocked ES256 auth e2e'
      : l2PublicOps.has(key)
        ? 'Mocked public e2e'
        : '—';
    const l3Parts = [];
    if (hasSuccess) l3Parts.push('Success');
    if (hasDenied) l3Parts.push('Outsider/role denied');
    if (anonymous.has(key)) l3Parts.push('Anonymous 401');
    if (isolated.has(key)) l3Parts.push('Account scope checked');
    if (utilities.has(key)) l3Parts.push('Two signed-in callers');
    if (hasInvalid) l3Parts.push('400 invalid');
    const l3Cell = l3Parts.length ? l3Parts.join(' · ') : 'Not in L3';
    const l4 = path.endsWith('/picture')
      ? '`g2a-account-pictures.sql`'
      : path.includes('/properties/deals/')
        ? 'Live participant and stranger checks in L3'
        : sqlByTag[tag] ?? '—';

    let gap = 'None (live L3 + SQL RLS)';
    if (!isBearer) {
      gap = hasSuccess
        ? 'None (public route — role denial N/A, verified in L3)'
        : 'Public route (role denial N/A; exercised via L5/unit, not L3)';
    } else if (!hasSuccess && !hasDenied) {
      gap = 'Live L3 HTTP success & outsider denial not yet executed (covered by L1 401 + L4 SQL RLS)';
    } else if (!hasSuccess) {
      gap = 'Live L3 HTTP write success not executed (mutating workflow covered by L4 SQL RLS / L5 integration)';
    } else if (isolated.has(key)) {
      gap = 'Self-scoped result or write. Another account has its own scope.';
    } else if (utilities.has(key)) {
      gap = 'Shared utility. No participant restriction applies.';
    } else if (!hasDenied) {
      gap = 'Missing signed-in boundary evidence';
    }
    const evidence = [l3Denied, isolated, utilities].filter((set) => set.has(key)).length;
    if (isBearer && (!anonymous.has(key) || !hasSuccess || evidence !== 1)) {
      throw new Error('Missing or conflicting live evidence for ' + key);
    }
    if (!isBearer && (anonymous.has(key) || evidence)) {
      throw new Error('Unexpected private evidence for ' + key);
    }

    rows.push({ tag, key, isBearer, l1, l2, l3Cell, l4, gap, hasSuccess, hasDenied });
  }
}

rows.sort((a, b) => a.tag.localeCompare(b.tag) || a.key.localeCompare(b.key));

const openapiKeys = new Set(rows.map((r) => r.key));
const unknownL3Keys = [...new Set([...l3Success, ...l3Denied, ...l3Invalid, ...anonymous, ...isolated, ...utilities])].filter(
  (k) => !openapiKeys.has(k),
);
if (unknownL3Keys.length > 0) {
  throw new Error(`L3 results contain operation keys missing from openapi.json: ${unknownL3Keys.join(', ')}`);
}

const groupCount = new Set(rows.map((r) => r.tag)).size;
const totalOps = rows.length;
const bearerOps = rows.filter((r) => r.isBearer).length;
const publicOps = totalOps - bearerOps;
const l3AnyCount = rows.filter((r) => r.hasSuccess || r.hasDenied).length;
const l3SuccessCount = rows.filter((r) => r.hasSuccess).length;
const l3DeniedCount = rows.filter((r) => r.hasDenied).length;
const l3BothCount = rows.filter((r) => r.hasSuccess && r.hasDenied).length;
const l3UncoveredPrivate = rows.filter(
  (r) => r.isBearer && !r.hasSuccess && !r.hasDenied,
).length;
const l3UncoveredPublic = rows.filter(
  (r) => !r.isBearer && !r.hasSuccess && !r.hasDenied,
).length;
const l3Uncovered = l3UncoveredPrivate + l3UncoveredPublic;

const lines = [
  '# Operation-by-Operation Authenticated Endpoint Permission Matrix',
  '',
  `Generated from [openapi.json](openapi.json) (**${totalOps} operations** across **${groupCount} groups**: **${bearerOps} Bearer-protected**, **${publicOps} public**) and live 5-actor execution of \`backend/scripts/verify-endpoint-permissions.mjs\`.`,
  '',
  `> **Accounting honesty:** Group coverage (${groupCount}/${groupCount} groups touched) is **not** equated with complete per-operation live HTTP coverage. Every operation below is tracked individually across mocked HTTP tests (L1/L2), live 5-actor NestJS + Supabase Auth + PostgreSQL RLS execution (L3), real PG 18 SQL RLS replay (L4), and connected Flutter integration (L5).`,
  '',
  '## Exact Operation Counts',
  '',
  '| Metric | Count | Denominator | Real DB / RLS? |',
  '| --- | ---: | ---: | --- |',
  `| **L1 — Anonymous & invalid-Bearer 401 sweep** (\`auth-boundaries.e2e-spec.ts\`) | **${bearerOps}** | ${bearerOps} private ops | No (NestJS + real \`SupabaseAuthGuard\`) |`,
  `| **L2 — Mocked ES256 authenticated e2e** (\`property-history-permissions\`, \`owner-listing-specs\`) | **${l2AuthOps.size}** | ${bearerOps} private ops | No (signed ES256 JWT + mocked RPC) |`,
  `| **L3 — Live 5-actor API matrix (any check: success or denial)** | **${l3AnyCount}** | ${totalOps} ops | **Yes (real Auth + NestJS + PostgreSQL RLS)** |`,
  `| **L3 — Live authorized HTTP success (200/201/204)** | **${l3SuccessCount}** | ${totalOps} ops | **Yes (real Auth + NestJS + PostgreSQL RLS)** |`,
  `| **L3 — Anonymous request rejected with 401** | **${anonymous.size}** | ${bearerOps} private ops | Live API guard |`,
  `| **L3 — Account isolation or reviewer capability** | **${isolated.size}** | ${bearerOps} private ops | Live synthetic accounts |`,
  `| **L3 — Shared utility available to two authenticated callers** | **${utilities.size}** | ${bearerOps} private ops | Live synthetic accounts |`,
  `| **L3 — Live outsider/wrong-role denial (403/404 or RLS survival)** | **${l3DeniedCount}** | ${bearerOps} private ops | **Yes (real Auth + NestJS + PostgreSQL RLS)** |`,
  `| **L3 — Both live authorized success AND live outsider/role denial** | **${l3BothCount}** | ${bearerOps} private ops | **Yes (real Auth + NestJS + PostgreSQL RLS)** |`,
  `| **Operations not yet executed in L3** (${l3UncoveredPrivate} private covered by L1 401 + L4 SQL RLS/L5; ${l3UncoveredPublic} public covered by L5/unit) | **${l3Uncovered}** | ${totalOps} ops | L4 SQL RLS is real PG 18 |`,
  '',
  `## Operation-by-Operation Register (All ${totalOps} Operations)`,
  '',
  '| Group | Operation | L1 (Auth Guard) | L2 (Mocked Auth e2e) | L3 (Live 5-Actor PostgreSQL RLS) | L4 (Real PG 18 SQL RLS) | Remaining Gap |',
  '| --- | --- | --- | --- | --- | --- | --- |',
  ...rows.map(
    (r) => `| ${r.tag} | \`${r.key}\` | ${r.l1} | ${r.l2} | ${r.l3Cell} | ${r.l4} | ${r.gap} |`,
  ),
  '',
];

writeFileSync(
  resolve(repoRoot, 'docs/api/endpoint-permission-matrix.md'),
  lines.join('\n'),
  'utf8',
);

console.log(
  JSON.stringify(
    {
      totalOps,
      bearerOps,
      publicOps,
      l3AnyCount,
      l3SuccessCount,
      l3DeniedCount,
      anonymous: anonymous.size,
      isolated: isolated.size,
      utilities: utilities.size,
      l3BothCount,
      l3Uncovered,
    },
    null,
    2,
  ),
);
