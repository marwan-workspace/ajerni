import { test } from 'node:test';
import assert from 'node:assert/strict';
import { score } from './score-referrals.mjs';

const csv = (column, ids) => ['pair_id,' + column, ...Array.from({ length: 12 },
  (_, i) => 'pair-' + (i + 1) + ',' + Number(ids.includes(i + 1)))].join('\n');
const labels = csv('refer', [1, 2, 4, 7, 10, 12]);
const gallery = csv('flagged', [1, 2, 6, 7, 8, 12]);

test('scores all twelve gallery cases by pair ID regardless of order', () => {
  const [header, ...rows] = gallery.split('\n');
  assert.deepEqual(score(labels, [header, ...rows.reverse()].join('\r\n')), {
    pairs: 12, workload: 6, tp: 4, fp: 2, tn: 4, fn: 2,
    precision: 2/3, recall: 2/3, f1: 2/3, falsePositiveRate: 1/3,
  });
  assert.equal(score(labels, csv('flagged', [7, 8, 12])).f1, 4/9);
  assert.equal(score(labels, csv('flagged', [])).precision, null);
  assert.equal(score(csv('refer', []), gallery).recall, null);
});

test('rejects missing, unknown, duplicate, undecided and extra fields', () => {
  for (const file of [gallery.split('\n').slice(0, -1).join('\n'),
    gallery.replace('pair-1,', 'pair-99,'), gallery + '\npair-1,1',
    gallery.replace('pair-1,1', 'pair-1,?'), gallery + ',extra']) {
    assert.throws(() => score(labels, file));
  }
});
