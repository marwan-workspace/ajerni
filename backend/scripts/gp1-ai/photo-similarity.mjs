// Offline research only. No storage reads, identity signals or enforcement.
import sharp from 'sharp';

async function pixels(data) {
  if (!Buffer.isBuffer(data) || !data.length || data.length > 8 * 1024 * 1024)
    throw new Error('Expected a bounded image');
  const image = sharp(data, { limitInputPixels: 16000000 });
  const meta = await image.metadata();
  if (!['jpeg', 'webp', 'png'].includes(meta.format) || meta.pages > 1)
    throw new Error('Expected a single still photo');
  return image.rotate().flatten({ background: 'white' })
    .resize(24, 24, { fit: 'fill' }).greyscale().raw().toBuffer();
}

function centered(values) {
  const mean = values.reduce((a, b) => a + b, 0) / values.length;
  const residual = Array.from(values, value => value - mean);
  const length = Math.sqrt(residual.reduce((sum, x) => sum + x * x, 0));
  // Blank walls, placeholders and low-detail crops do not support a match.
  if (length / Math.sqrt(values.length) < 12) return null;
  return residual.map(x => x / length);
}

export async function comparePhotos(first, second) {
  const a = centered(await pixels(first));
  const b = centered(await pixels(second));
  if (!a || !b) return { signal: 'insufficient_detail' };
  const similarity = a.reduce((sum, x, i) => sum + x * b[i], 0);
  return {
    signal: similarity >= 0.98 ? 'similar_composition' : 'no_match',
    similarity: Math.round(similarity * 10000) / 10000,
  };
}
