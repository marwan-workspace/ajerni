// Exercise the compiled staff signal, including the listing-level rule.
// These labels reflect constructed scenarios, not independent fraud judgments.
import assert from 'node:assert/strict';
import sharp from 'sharp';
import {
  duplicatePairs,
  photoPrint,
} from '../dist/listing-reports/photo-similarity.js';

function frame(seed) {
  const pixels = Buffer.alloc(256 * 256);
  for (let i = 0; i < pixels.length; i++) {
    const x = Math.floor((i % 256) / 32);
    const y = Math.floor(i / 8192);
    pixels[i] = 25 + ((x * (seed + 3) * 17 + y * 13 * seed + x * y * 29) % 195);
  }
  return sharp(pixels, { raw: { width: 256, height: 256, channels: 1 } });
}

const label = Buffer.from(
  '<svg width="256" height="256" xmlns="http://www.w3.org/2000/svg">' +
    '<path d="M0 160 L256 96" stroke="white" stroke-opacity="0.8" stroke-width="28"/></svg>',
);
const listing = (id, photos, area = 125, ownerId = id) => ({
  id,
  ownerId,
  title: id,
  city: 'Amman',
  bedrooms: 3,
  area,
  photos,
});

let tp = 0,
  fp = 0,
  tn = 0,
  fn = 0;
const errors = {};
for (let seed = 1; seed <= 8; seed++) {
  const images = {
    original: frame(seed).png(),
    different: frame(seed + 1).png(),
    resized: frame(seed).resize(110).jpeg({ quality: 50 }),
    mirrored: frame(seed).flop().png(),
    brighter: frame(seed).modulate({ brightness: 1.15 }).webp(),
    cropped: frame(seed)
      .extract({ left: 15, top: 15, width: 226, height: 226 })
      .png(),
    marked: frame(seed)
      .composite([{ input: label }])
      .png(),
  };
  const prints = new Map();
  for (const [key, image] of Object.entries(images))
    prints.set(key, await photoPrint(await image.toBuffer()));
  function check(group, expected, left, right) {
    const flags = (a, b) => duplicatePairs([a, b], prints, []).length > 0;
    const actual = flags(left, right);
    assert.equal(actual, flags(right, left), 'order dependence in ' + group);
    if (actual !== expected) errors[group] = (errors[group] ?? 0) + 1;
    if (expected && actual) tp++;
    if (expected && !actual) fn++;
    if (!expected && actual) fp++;
    if (!expected && !actual) tn++;
  }
  for (const kind of ['resized', 'mirrored', 'brighter', 'cropped', 'marked'])
    check(kind, true, listing('a', ['original']), listing('b', [kind]));
  check(
    'unrelated',
    false,
    listing('a', ['original']),
    listing('b', ['different']),
  );
  check(
    'shared lobby',
    false,
    listing('a', ['original', 'mirrored']),
    listing('b', ['resized'], 180),
  );
  check(
    'shared gallery, one owner',
    false,
    listing('a', ['original', 'different']),
    listing('b', ['mirrored', 'different'], 180, 'a'),
  );
  check(
    'two scenes, different owners',
    true,
    listing('a', ['original', 'different']),
    listing('b', ['mirrored', 'different'], 180),
  );
  // Legitimate agents can advertise different units with the same floor plan.
  check(
    'licensed stock photo',
    false,
    listing('a', ['original']),
    listing('b', ['mirrored']),
  );
}
const ratio = (n, d) => (d ? Number((n / d).toFixed(4)) : null);
console.log({
  syntheticPairs: tp + fp + tn + fn,
  tp,
  fp,
  tn,
  fn,
  referrals: tp + fp,
  precision: ratio(tp, tp + fp),
  recall: ratio(tp, tp + fn),
  f1: ratio(2 * tp, 2 * tp + fp + fn),
  errors,
});
