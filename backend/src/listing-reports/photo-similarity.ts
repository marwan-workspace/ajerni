// Flags listings whose photos look alike after resizing, brightening, trimming
// or mirroring. A signal only: staff decide. Watermarked copies mostly escape.
import type { SupabaseClient } from '@supabase/supabase-js';
import sharp from 'sharp';
import { throwDataApiError } from '../supabase/data-api-error';

const side = 32;
const blocks = 8;
const crops = [0, 0.02, 0.04, 0.06, 0.08, 0.1, 0.12];
const threshold = 0.95;

interface View {
  pixels: Float64Array;
  // The same picture as 8 by 8 averages, and the length of what they leave out.
  coarse: Float64Array;
  rest: number;
}

export interface PhotoPrint {
  views: View[];
  mirrored: View[];
}

function summarize(pixels: Float64Array): View {
  const size = side / blocks;
  const coarse = new Float64Array(blocks * blocks);
  pixels.forEach((x, i) => {
    const row = Math.floor(i / side / size);
    coarse[row * blocks + Math.floor((i % side) / size)] += x / size;
  });
  return { pixels, coarse, rest: Math.sqrt(Math.max(0, 1 - dot(coarse, coarse))) };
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
  return { views: views.map(summarize), mirrored: mirrored.map(summarize) };
}

function dot(a: Float64Array, b: Float64Array): number {
  let sum = 0;
  for (let i = 0; i < a.length; i++) sum += a[i] * b[i];
  return sum;
}

function matches(a: View, b: View): boolean {
  // Detail outside the averages adds at most rest * rest (Cauchy-Schwarz), so
  // this skips the full comparison only when it could not reach the threshold.
  const most = dot(a.coarse, b.coarse) + a.rest * b.rest;
  return most >= threshold - 1e-9 && dot(a.pixels, b.pixels) >= threshold;
}

export function looksAlike(a: PhotoPrint, b: PhotoPrint): boolean {
  const either = (x: PhotoPrint, whole: View) =>
    x.views.some((v) => matches(v, whole)) ||
    x.mirrored.some((v) => matches(v, whole));
  return either(a, b.views[0]) || either(b, a.views[0]);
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

// A gallery can contain a resized or flipped copy of the same lobby.
// Require two visually distinct scenes in *both* galleries. Keeping the
// possible matches avoids picking a different result when images are sorted.
function hasEvidence(
  left: string[],
  right: string[],
  prints: Map<string, PhotoPrint | null>,
  requireTwo: boolean,
): boolean {
  const matches: [PhotoPrint, PhotoPrint][] = [];
  const rightPhotos = new Set(right);
  for (const x of new Set(left)) {
    const p = prints.get(x);
    if (!p) continue;
    for (const y of rightPhotos) {
      const q = prints.get(y);
      if (!q || !looksAlike(p, q)) continue;
      if (!requireTwo) return true;
      if (
        matches.some(
          ([a, b]) =>
            a !== p && b !== q && !looksAlike(a, p) && !looksAlike(b, q),
        )
      )
        return true;
      matches.push([p, q]);
    }
  }
  return false;
}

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
      const sameHome =
        a.city.trim().toLowerCase() === b.city.trim().toLowerCase() &&
        a.bedrooms !== null &&
        a.bedrooms === b.bedrooms &&
        !!a.area &&
        !!b.area &&
        Math.abs(a.area - b.area) <= 0.05 * Math.min(a.area, b.area);
      // One owner often reuses building or lobby shots across different homes.
      if (!sameHome && a.ownerId === b.ownerId) continue;
      if (hasEvidence(a.photos, b.photos, prints, !sameHome))
        found.push({
          reason: 'similar_photos',
          first: reference(a),
          second: reference(b),
        });
    }
  return found;
}

// Keyed by content hash, so an unchanged photo is read and decoded once.
const sharedCache = new Map<string, PhotoPrint | null>();

export async function similarPhotoSignals(
  client: SupabaseClient,
  known: { first: { id: string }; second: { id: string } }[],
  cache = sharedCache,
): Promise<Signal[]> {
  const listed = await client.rpc('list_photo_review_candidates');
  if (listed.error || !Array.isArray(listed.data))
    throwDataApiError(listed.error);
  const listings = listed.data as Candidate[];
  const needed = new Set(listings.flatMap((l) => l.photos));
  // Another reviewer can evict shared entries while this request awaits reads.
  const prints = new Map<string, PhotoPrint | null>();
  const missing: string[] = [];
  for (const hash of needed) {
    const print = cache.get(hash);
    if (print === undefined) missing.push(hash);
    else prints.set(hash, print);
  }
  for (let at = 0; at < missing.length; at += 20) {
    const read = await client.rpc('read_photo_review_images', {
      p_hashes: missing.slice(at, at + 20),
    });
    if (read.error || !Array.isArray(read.data)) throwDataApiError(read.error);
    await Promise.all(
      (read.data as { hash: string; image: string }[]).map(async (row) => {
        const print = await photoPrint(Buffer.from(row.image, 'base64'));
        prints.set(row.hash, print);
        cache.set(row.hash, print);
        if (cache.size > 1000) cache.delete(cache.keys().next().value!);
      }),
    );
  }
  return duplicatePairs(listings, prints, known);
}
