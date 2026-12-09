import { execFileSync, spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const repository = 'https://github.com/marwan-workspace/ajerni';
const root = fileURLToPath(new URL('../', import.meta.url));
const output = new URL('../docs/releases/history.md', import.meta.url);
const evidence = JSON.parse(readFileSync(new URL('../docs/releases/catalog-evidence.json', import.meta.url), 'utf8'));
const matrix = readFileSync(new URL('../docs/requirements/traceability.md', import.meta.url), 'utf8');
const matrixIssues = new Map(
  [...matrix.matchAll(/^\| <a name="([^"]+)"><\/a>([A-Z]+-\d+) \| [^|\n]+ \| \[(#\d+)\]\(([^)]+)\) \|/gm)]
    .map(([, anchor, id, issue, url]) => [id, { anchor, issue, url }]),
);

function git(...args) {
  return execFileSync('git', args, { cwd: root, encoding: 'utf8' }).trimEnd();
}

function isAncestor(commit, tip) {
  const result = spawnSync('git', ['merge-base', '--is-ancestor', commit, tip], { cwd: root, encoding: 'utf8' });
  if (result.status === 0) return true;
  if (result.status === 1) return false;
  throw result.error ?? new Error(result.stderr.trim());
}

function cell(value) {
  return value.replaceAll('|', '&#124;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
}

const mode = process.argv[2] ?? '--write';
if (!['--write', '--check'].includes(mode) || process.argv.length > 3) {
  console.error('Usage: node tool/release-history.mjs [--write|--check]');
  process.exit(1);
}

const fields = '%(refname)%00%(objectname)%00%(*objectname)%00%(objecttype)%00%(contents:subject)';
const refs = git('for-each-ref', '--sort=-version:refname', '--format=' + fields, 'refs/tags');
if (!refs) {
  console.error('No Git tags found. Fetch the audited refs before generating the catalog.');
  process.exit(1);
}
const dev = git('rev-parse', '--verify', 'refs/remotes/origin/dev^{commit}');
const main = git('rev-parse', '--verify', 'refs/remotes/origin/main^{commit}');
const rows = refs.split(/\r?\n/).map((row) => {
  const [ref, object, peeled, type, annotation] = row.split('\0');
  const tag = ref.slice('refs/tags/'.length);
  const commit = git('rev-parse', '--verify', ref + '^{commit}');
  return { tag, commit, object, annotated: type === 'tag' && Boolean(peeled), annotation };
});
const tags = new Set(rows.map(({ tag }) => tag));
const checkpoints = new Map();
for (const [id, versions] of Object.entries(evidence.requirements)) {
  const requirement = matrixIssues.get(id);
  if (!requirement) throw new Error('Requirement anchor or issue missing for ' + id);
  for (const version of versions) {
    const tag = 'history/' + version;
    if (!tags.has(tag)) throw new Error('Unknown checkpoint in catalog evidence: ' + tag);
    const entries = checkpoints.get(tag) ?? [];
    entries.push({ id, ...requirement });
    checkpoints.set(tag, entries);
  }
}
for (const version of [...evidence.prototypes, ...evidence.demos]) {
  if (!tags.has('history/' + version)) throw new Error('Unknown scoped checkpoint: ' + version);
}
for (const tag of Object.keys(evidence.releases)) {
  if (!/^v(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)$/.test(tag) || !tags.has(tag)) {
    throw new Error('Published release evidence must reference an existing official tag: ' + tag);
  }
}

const groups = new Map();
const ancestry = new Map();
const featureTitles = new Map();
const dupes = [];
for (const row of rows) {
  const { tag, commit, object, annotated, annotation } = row;
  const version = tag.replace(/^history\//, '');
  const isHistory = tag.startsWith('history/');
  const isOfficial = /^v(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)$/.test(tag);
  const release = evidence.releases[tag];
  const group = isHistory ? 'Development checkpoints'
    : isOfficial ? 'Official versions' : tag.startsWith('audit/') ? 'Audit checkpoints' : 'Other tags';
  if (!ancestry.has(commit)) {
    ancestry.set(commit, { main: isAncestor(commit, main), dev: isAncestor(commit, dev) });
  }
  const upstream = ancestry.get(commit);
  const scope = evidence.prototypes.includes(version) ? ' · prototype'
    : evidence.demos.includes(version) ? ' · demo' : '';
  const status = isHistory ? (upstream.main ? 'Main baseline' : upstream.dev ? 'Integrated in dev' : 'Outside dev ancestry') + scope
    : isOfficial ? (release ? '[Published](' + release + ')' : 'Official tag · release unrecorded')
    : group === 'Audit checkpoints' ? 'Audit reference' : 'Unclassified';
  if (release && (!annotated || !upstream.main)) {
    throw new Error('Published release is outside the annotated main release policy: ' + tag);
  }
  const title = (annotation || git('show', '-s', '--format=%s', commit))
    .replace(/^Historical Ajerni feature /, '')
    .split(/\.\s+(?:Evidence\b|Verified\b|Bilateral\b|PR\s+#)|\s+\(PR\s+#/)[0]
    .replace(/\.$/, '');
  const prNumbers = [...new Set([...annotation.matchAll(/#(\d+)/g)].map((match) => match[1]))];
  const pullRequests = prNumbers.map((pr) => '[#' + pr + '](' + repository + '/pull/' + pr + ')');
  const requirements = checkpoints.get(tag) ?? [];
  const issues = new Map(requirements.map(({ issue, url }) => [issue, url]));
  const requirementLinks = requirements.map(({ id, anchor }) => '[' + id + '](../requirements/traceability.md#' + anchor + ')');
  const issueLinks = [...issues].map(([issue, url]) => '[' + issue + '](' + url + ')');
  const trace = [requirementLinks.join(', '), issueLinks.join(', ')].filter(Boolean).join(' · ');
  const id = tag.toLowerCase().replace(/[^a-z0-9]+/g, '-');
  const tagLink = '<a name="' + id + '"></a>[`' + cell(tag) + '`](' + repository + '/tree/' + encodeURI(tag) + ')';
  const entry = [
    cell(title),
    tagLink,
    status,
    trace || '—',
    pullRequests.join(', ') || '—',
    '[`' + commit.slice(0, 10) + '`](' + repository + '/commit/' + commit + ')',
    annotated ? '`' + object + '`' : '—',
  ].join(' | ');
  if (!groups.has(group)) groups.set(group, []);
  groups.get(group).push(entry);

  if (isHistory) {
    const key = commit + ':' + title.toLowerCase().replace(/[^a-z0-9]/g, '');
    if (featureTitles.has(key)) dupes.push([featureTitles.get(key), tag, commit]);
    featureTitles.set(key, tag);
  }
}

const auditCount = groups.get('Audit checkpoints')?.length ?? 0;
const lines = [
  '# Ajerni version catalog',
  '',
  'Search this page for a feature name, tag, issue, or PR. Checkpoints are newest first by version. The commit link opens the exact tagged commit. The tag object records the annotated ref for verification.',
  '',
  '[Start working](../governance/branches.md) · [Requirements and tests](../requirements/traceability.md) · [Release policy](README.md)',
  '',
  'History tags mark development checkpoints. Main baseline checkpoints belong to the original default-branch baseline. Integrated checkpoints are reachable from `dev` at generation. The demo and prototype labels describe scope. Issue links point to current workstream trackers, and PR links identify historical evidence. Some early PRs closed before their features were integrated through the shared baseline.',
  '',
  'This catalog records ' + (groups.get('Development checkpoints')?.length ?? 0)
    + ' development checkpoints, ' + auditCount + (auditCount === 1 ? ' audit ref' : ' audit refs')
    + ', and ' + Object.keys(evidence.releases).length + ' published GitHub releases.',
];

for (const name of ['Development checkpoints', 'Official versions', 'Audit checkpoints', 'Other tags']) {
  const entries = groups.get(name);
  if (!entries) continue;
  lines.push('', '## ' + name, '',
    '| Feature | Tag | Status | Requirement and current issue | PR evidence | Commit | Tag object |',
    '| --- | --- | --- | --- | --- | --- | --- |', ...entries.map((entry) => '| ' + entry + ' |'));
}
lines.push('', '## Repeated targets', '');
if (dupes.length) {
  lines.push('These entries share both a normalized feature title and a commit. Review the annotations and their history before approving any ref change.', '');
  for (const [first, second, commit] of dupes) lines.push('- `' + first + '` and `' + second + '` at `' + commit + '`.');
} else {
  lines.push('The catalog comparison found no tags with both the same feature title and the same commit. Several distinct features share an integration commit. See the [consolidation audit](../governance/consolidation.md#tag-review) for the reviewed groups.');
}
lines.push('', 'After verifying the local refs against GitHub, run `node tool/release-history.mjs` to regenerate the catalog. Update the [evidence mapping](catalog-evidence.json) for requirement links and published release URLs.');
const contents = lines.join('\n') + '\n';
if (mode === '--check') {
  if (readFileSync(output, 'utf8').replaceAll('\r\n', '\n') !== contents) {
    console.error('Version catalog is stale. Regenerate it with node tool/release-history.mjs.');
    process.exit(1);
  }
  console.log('Verified ' + rows.length + ' version records.');
} else {
  writeFileSync(output, contents);
}
