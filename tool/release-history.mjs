import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const repository = 'https://github.com/marwan-workspace/ajerni';
const root = fileURLToPath(new URL('../', import.meta.url));
const output = fileURLToPath(new URL('../docs/releases/history.md', import.meta.url));

function git(...args) {
  return execFileSync('git', args, { cwd: root, encoding: 'utf8' }).trimEnd();
}

function escapeCell(value) {
  return value.replaceAll('|', '&#124;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
}

const mode = process.argv[2] ?? '--write';
if (!['--write', '--check'].includes(mode) || process.argv.length > 3) {
  console.error('Usage: node tool/release-history.mjs [--write|--check]');
  process.exit(1);
}

const fields = '%(refname:short)%00%(objectname)%00%(*objectname)%00%(objecttype)%00%(contents:subject)';
const refs = git('for-each-ref', '--sort=version:refname', '--format=' + fields, 'refs/tags');
if (!refs) {
  console.error('No Git tags found. Fetch the audited refs before regenerating the inventory.');
  process.exit(1);
}

const categories = new Map();
const changedPaths = new Map();
for (const row of refs.split(/\r?\n/)) {
  const [tag, object, peeled, type, annotation] = row.split('\0');
  const target = git('rev-parse', '--verify', tag + '^{commit}');
  const group = tag.startsWith('history/') ? 'Feature history'
    : tag.startsWith('audit/') ? 'Audit checkpoints' : 'Other tags';
  const entries = categories.get(group) ?? [];

  if (!changedPaths.has(target)) {
    const names = git('diff-tree', '--root', '-m', '-r', '--no-commit-id', '--name-only', target);
    const modules = [...new Set(names.split(/\r?\n/).filter(Boolean).map((path) => path.split('/')[0]))];
    changedPaths.set(target, modules.map((module) => '`' + escapeCell(module) + '`').join(', ') || '—');
  }
  const evidence = [...new Set([...annotation.matchAll(/#(\d+)/g)].map((match) => match[1]))];
  const links = evidence.map((number) => '[#' + number + '](' + repository + '/pull/' + number + ')');
  const note = escapeCell((annotation || git('show', '-s', '--format=%s', target))
    .replace(/^Historical Ajerni feature /, ''));
  entries.push([
    '[`' + escapeCell(tag) + '`](' + repository + '/tree/' + encodeURI(tag) + ')',
    note,
    '[`' + target + '`](' + repository + '/commit/' + target + ')',
    type === 'tag' && peeled ? '`' + object + '`' : '—',
    changedPaths.get(target),
    links.join(', ') || '—',
  ].join(' | '));
  categories.set(group, entries);
}

const lines = [
  '# Ajerni tag history',
  '',
  'Generated from local Git refs with `node tool/release-history.mjs`. Compare local and remote refs before updating this file. Titles carry the recorded feature or audit description. Changed roots and the exact commit link show the scope available to review. Multiple feature tags can share a commit.',
  '',
  'A development tag records evidence for a feature or audit checkpoint. See the [release policy](README.md) for official versions and publication.',
];
for (const name of ['Feature history', 'Audit checkpoints', 'Other tags']) {
  const entries = categories.get(name);
  if (!entries) continue;
  lines.push('', '## ' + name, '', '| Tag | Description | Commit | Annotated tag object | Changed roots | PR evidence |',
    '| --- | --- | --- | --- | --- | --- |', ...entries.map((entry) => '| ' + entry + ' |'));
}
const contents = lines.join('\n') + '\n';

if (mode === '--check') {
  if (readFileSync(output, 'utf8').replaceAll('\r\n', '\n') !== contents) {
    console.error('Historical inventory is stale. Regenerate it with node tool/release-history.mjs.');
    process.exit(1);
  }
  console.log('Verified ' + refs.split(/\r?\n/).length + ' tag records.');
} else {
  writeFileSync(output, contents);
}
