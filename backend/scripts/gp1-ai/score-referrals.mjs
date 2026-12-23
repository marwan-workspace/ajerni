// Score blinded synthetic pair IDs only. No listing text, photos or personal data.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

function parse(text, column) {
  const [header, ...lines] = text.trim().split(/\r?\n/);
  if (header !== 'pair_id,' + column || lines.length === 0)
    throw new Error('Expected a populated two-column file for ' + column);
  const values = new Map();
  for (const line of lines) {
    const match = /^(pair-[0-9]{1,8}),([01])$/.exec(line);
    if (!match || values.has(match[1]))
      throw new Error('Invalid or duplicate pair in ' + column);
    values.set(match[1], match[2] === '1');
  }
  return values;
}

export function score(labels, results) {
  const expected = parse(labels, 'refer');
  const observed = parse(results, 'flagged');
  if (expected.size !== observed.size || [...expected.keys()].some(id => !observed.has(id)))
    throw new Error('Pair sets must match, including unflagged cases');
  let tp = 0, fp = 0, tn = 0, fn = 0;
  for (const [id, refer] of expected) {
    if (observed.get(id)) {
      if (refer) tp++; else fp++;
    } else if (refer) fn++;
    else tn++;
  }
  const ratio = (n, d) => d ? n / d : null;
  return {
    pairs: expected.size, workload: tp + fp, tp, fp, tn, fn,
    precision: ratio(tp, tp + fp), recall: ratio(tp, tp + fn),
    f1: ratio(2 * tp, 2 * tp + fp + fn), falsePositiveRate: ratio(fp, fp + tn),
  };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const [labels, results] = process.argv.slice(2);
    if (!labels || !results || labels === results) throw new Error();
    console.log(JSON.stringify(score(readFileSync(labels, 'utf8'), readFileSync(results, 'utf8'))));
  } catch {
    console.error('Check the label and prediction files, headers and complete pair IDs.');
    process.exitCode = 1;
  }
}
