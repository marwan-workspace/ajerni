// Flags listings whose photos look alike after resizing, brightening, trimming
// or mirroring. A signal only: staff decide. Watermarked copies mostly escape.
import type { SupabaseClient } from '@supabase/supabase-js';
import sharp from 'sharp';
import { throwDataApiError } from '../supabase/data-api-error';

const side = 32;
const crops = [0, 0.02, 0.04, 0.06, 0.08, 0.1, 0.12];
const threshold = 0.95;

export interface PhotoPrint {
  views: Float64Array[];
  mirrored: Float64Array[];
}

async function view(image: Buffer, crop: number): Promise<Float64Array | null> {
  const { width, height } = await sharp(image).metadata();
  const left = Math.round(width * crop);
  const top = Math.round(height * crop);
  const pixels = await sharp(image)
    .extract({ left, top, width: width - 2 * left, height: height - 2 * top })
    .resize(side, side, { fit: 'fill' })
    .greyscale()
    .raw()
    .toBuffer();
  const mean = pixels.reduce((a, b) => a + b, 0) / pixels.length;
  const values = Float64Array.from(pixels, (p) => p - mean);
  const length = Math.sqrt(values.reduce((sum, x) => sum + x * x, 0));
  // Blank walls and placeholders do not support a match.
  if (length / side < 12) return null;
  return values.map((x) => x / length);
}

export async function photoPrint(image: Buffer): Promise<PhotoPrint | null> {
  const views: Float64Array[] = [];
  for (const crop of crops) {
    const next = await view(image, crop);
    if (!next) return null;
    views.push(next);
  }
  const mirrored = views.map((v) =>
    v.map((_, i) => v[i - (i % side) + side - 1 - (i % side)]),
  );
  return { views, mirrored };
}

function dot(a: Float64Array, b: Float64Array): number {
  let sum = 0;
  for (let i = 0; i < a.length; i++) sum += a[i] * b[i];
  return sum;
}

export function looksAlike(a: PhotoPrint, b: PhotoPrint): boolean {
  return [
    [a, b],
    [b, a],
  ].some(([x, y]) =>
    [...x.views, ...x.mirrored].some((v) => dot(v, y.views[0]) >= threshold),
  );
}

export interface Candidate {
  id: string;
  ownerId: string;
  title: string;
  city: string;
  bedrooms: number | null;
  area: number | null;
  photos: string[];
}

type Reference = { id: string; title: string; city: string };
type Signal = {
  reason: 'similar_photos';
  first: Reference;
  second: Reference;
};

/**
 * Matching city, bedrooms and size need one alike photo. Otherwise two are
 * needed, from different owners.
 */
export function duplicatePairs(
  listings: Candidate[],
  prints: Map<string, PhotoPrint | null>,
  known: { first: { id: string }; second: { id: string } }[],
): Signal[] {
  const seen = new Set(known.map((k) => [k.first.id, k.second.id].sort().join()));
  const reference = ({ id, title, city }: Candidate) => ({ id, title, city });
  const found: Signal[] = [];
  for (let i = 0; i < listings.length; i++)
    for (let j = i + 1; j < listings.length; j++) {
      const a = listings[i];
      const b = listings[j];
      if (seen.has([a.id, b.id].sort().join())) continue;
      const matches = a.photos.filter((x) => {
        const p = prints.get(x);
        return (
          p &&
          b.photos.some((y) => {
            const q = prints.get(y);
            return q && looksAlike(p, q);
          })
        );
      }).length;
      const sameHome =
        a.city.trim().toLowerCase() === b.city.trim().toLowerCase() &&
        a.bedrooms !== null &&
        a.bedrooms === b.bedrooms &&
        !!a.area &&
        !!b.area &&
        Math.abs(a.area - b.area) <= 0.05 * a.area;
      // One owner often reuses building or lobby shots across different homes.
      const reusable = a.ownerId !== b.ownerId;
      if ((matches >= 1 && sameHome) || (matches >= 2 && reusable))
        found.push({
          reason: 'similar_photos',
          first: reference(a),
          second: reference(b),
        });
    }
  return found;
}

// Keyed by content hash, so an unchanged photo is read and decoded once.
const cache = new Map<string, PhotoPrint | null>();

export async function similarPhotoSignals(
  client: SupabaseClient,
  known: { first: { id: string }; second: { id: string } }[],
): Promise<Signal[]> {
  const listed = await client.rpc('list_photo_review_candidates');
  if (listed.error || !Array.isArray(listed.data))
    throwDataApiError(listed.error);
  const listings = listed.data as Candidate[];
  const missing = [...new Set(listings.flatMap((l) => l.photos))].filter(
    (hash) => !cache.has(hash),
  );
  for (let at = 0; at < missing.length; at += 20) {
    const read = await client.rpc('read_photo_review_images', {
      p_hashes: missing.slice(at, at + 20),
    });
    if (read.error || !Array.isArray(read.data)) throwDataApiError(read.error);
    for (const row of read.data as { hash: string; image: string }[]) {
      if (cache.size >= 1000) cache.clear();
      cache.set(row.hash, await photoPrint(Buffer.from(row.image, 'base64')));
    }
  }
  return duplicatePairs(listings, cache, known);
}
