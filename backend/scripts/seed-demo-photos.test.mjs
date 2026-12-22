import { test } from 'node:test';
import assert from 'node:assert/strict';
import { seedGallery } from './seed-gallery.mjs';

const plan = [{ caption: 'Cover' }, { caption: 'Kitchen' }, { caption: 'Balcony' }];

test('a failed upload stops at its slot and resumes the missing suffix', async () => {
  const photos = [];
  const calls = [];
  let fail = true;
  const upload = async (spec, index) => {
    calls.push(index);
    if (index === 1 && fail) throw new Error('offline');
    photos.push({ caption: spec.caption });
  };
  await assert.rejects(seedGallery(photos.slice(), plan, upload), /offline/);
  assert.deepEqual(calls, [0, 1]);
  fail = false;
  assert.equal(await seedGallery(photos.slice(), plan, upload), 2);
  assert.equal(await seedGallery(photos.slice(), plan, upload), 0);
  assert.deepEqual(calls, [0, 1, 1, 2]);
  assert.deepEqual(photos, plan);
});

test('never append to a partial gallery with a different order or unconfirmed caption', async () => {
  for (const caption of ['Kitchen', '', 'User photo']) {
    await assert.rejects(seedGallery([{ caption }], plan, () => assert.fail()), /prefix/);
  }
});
