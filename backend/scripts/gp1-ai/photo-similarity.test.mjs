import assert from 'node:assert/strict';
import test from 'node:test';
import sharp from 'sharp';
import { comparePhotos } from './photo-similarity.mjs';

// Generated geometric frames exercise the image pipeline without user media.
function frame(seed) {
  const data = Buffer.alloc(96 * 96);
  for (let i = 0; i < data.length; i++) {
    const x = Math.floor(i % 96 / 12);
    const y = Math.floor(i / 96 / 12);
    data[i] = 30 + (x * (seed + 5) * 17 + y * 13 * seed + x * y * 29) % 190;
  }
  return sharp(data, { raw: { width: 96, height: 96, channels: 1 } });
}

test('resizing and lossy encoding preserve the synthetic composition', async () => {
  for (let i = 1; i <= 12; i++) {
    const source = await frame(i).png().toBuffer();
    const copy = await frame(i).resize(70, 70).jpeg({ quality: 65 }).toBuffer();
    const different = await frame(i + 1).webp().toBuffer();
    assert.equal((await comparePhotos(source, copy)).signal, 'similar_composition');
    assert.equal((await comparePhotos(source, different)).signal, 'no_match');
  }
});

test('low detail and invalid files cannot produce a positive signal', async () => {
  const flat = await sharp({ create: { width: 64, height: 64, channels: 3, background: 'white' } })
    .png().toBuffer();
  assert.deepEqual(await comparePhotos(flat, flat), { signal: 'insufficient_detail' });
  await assert.rejects(comparePhotos(Buffer.from('invalid'), flat));
  await assert.rejects(comparePhotos(Buffer.alloc(0), flat));
});
