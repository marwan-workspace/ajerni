import type { SupabaseClient } from '@supabase/supabase-js';
import sharp from 'sharp';
import {
  duplicatePairs,
  looksAlike,
  photoPrint,
  similarPhotoSignals,
  type Candidate,
  type PhotoPrint,
} from './photo-similarity';

// A deterministic patterned scene, different for each seed.
const scene = (seed: number) => {
  const shapes = Array.from({ length: 14 }, (_, i) => {
    const n = (seed * 7919 + i * 104729) % 1000;
    return `<rect x="${n % 500}" y="${(n * 7) % 350}" width="${60 + (n % 120)}" height="${40 + (n % 90)}" fill="hsl(${n % 360},60%,${20 + (n % 60)}%)"/>`;
  }).join('');
  return sharp(
    Buffer.from(
      `<svg xmlns="http://www.w3.org/2000/svg" width="640" height="480"><rect width="640" height="480" fill="#ddd"/>${shapes}</svg>`,
    ),
  )
    .png()
    .toBuffer();
};

const listing = (id: string, photos: string[], area = 120): Candidate => ({
  id,
  ownerId: id,
  title: id,
  city: 'Amman',
  bedrooms: 3,
  area,
  photos,
});

describe('photo similarity', () => {
  it('uses the same five-percent area tolerance in either listing order', async () => {
    const prints = new Map([['shared', await photoPrint(await scene(1))]]);
    // A ten square metre difference is within five percent of 200, not 199.
    for (const area of [200, 199]) {
      const small = listing('1', ['shared'], area);
      const large = listing('2', ['shared'], area + 10);
      for (const order of [
        [small, large],
        [large, small],
      ])
        expect(duplicatePairs(order, prints, [])).toHaveLength(
          area === 200 ? 1 : 0,
        );
    }
  });

  it('counts two distinct scenes on both sides even when galleries contain copies', async () => {
    const first = await scene(1);
    const prints = new Map([
      ['a', await photoPrint(first)],
      ['copy', await photoPrint(await sharp(first).flop().jpeg().toBuffer())],
      ['b', await photoPrint(await scene(2))],
      ['blank', null],
    ]);
    for (const [left, right, expected] of [
      [['a', 'a'], ['a'], 0],
      [['a', 'copy'], ['a', 'blank'], 0],
      [['a', 'copy'], ['a', 'copy'], 0],
      [['a', 'copy', 'b'], ['b', 'a'], 1],
    ] as const) {
      const x = listing('1', [...left]);
      const y = listing('2', [...right], 200);
      for (const order of [
        [x, y],
        [y, x],
      ])
        expect(duplicatePairs(order, prints, [])).toHaveLength(expected);
    }
  });

  it('matches altered copies and not different photos', async () => {
    const original = await scene(1);
    const print = (await photoPrint(original))!;
    for (const copy of [
      sharp(original).resize(320).jpeg({ quality: 40 }),
      sharp(original).flop().png(),
      sharp(original)
        .extract({ left: 32, top: 24, width: 576, height: 432 })
        .png(),
    ])
      expect(
        looksAlike(print, (await photoPrint(await copy.toBuffer()))!),
      ).toBe(true);
    expect(looksAlike(print, (await photoPrint(await scene(2)))!)).toBe(false);
  });

  it('gives the same answer as comparing every pixel, including near the threshold', async () => {
    const [a, b] = await Promise.all([scene(1), scene(2)]);
    const blends = await Promise.all(
      Array.from({ length: 21 }, (_, i) =>
        sharp(a)
          .composite([
            {
              input: Buffer.from(
                `<svg width="640" height="480"><rect width="640" height="480" fill="#000" fill-opacity="${i / 20}"/></svg>`,
              ),
              blend: 'dest-out',
            },
            { input: b, blend: 'dest-over' },
          ])
          .png()
          .toBuffer(),
      ),
    );
    const prints = (
      await Promise.all([...blends, await scene(3)].map(photoPrint))
    ).filter((p) => p !== null);
    // The original rule: any crop or mirror of one against the whole other.
    const best = (x: PhotoPrint, y: PhotoPrint) =>
      Math.max(
        ...[...x.views, ...x.mirrored].map((v) =>
          v.pixels.reduce((sum, n, i) => sum + n * y.views[0].pixels[i], 0),
        ),
      );
    const scores: number[] = [];
    for (const x of prints)
      for (const y of prints) {
        const score = Math.max(best(x, y), best(y, x));
        scores.push(score);
        expect(looksAlike(x, y)).toBe(score >= 0.95);
      }
    // Guard the fixture: it must exercise both sides close to 0.95.
    expect(scores.some((n) => n >= 0.95 && n < 0.965)).toBe(true);
    expect(scores.some((n) => n < 0.95 && n > 0.935)).toBe(true);
  });

  it('keeps the photos a request needs when the cache is full', async () => {
    const photo = await scene(4);
    const copy = await sharp(photo).flop().png().toBuffer();
    const blank = await sharp({
      create: { width: 8, height: 8, channels: 3, background: '#fff' },
    })
      .png()
      .toBuffer();
    const images: Record<string, Buffer> = { original: photo, copy };
    let listings: Candidate[] = [];
    const reads: string[] = [];
    const client = {
      rpc: async (name: string, args?: { p_hashes: string[] }) => {
        if (name === 'list_photo_review_candidates')
          return { data: listings, error: null };
        reads.push(...args!.p_hashes);
        return {
          data: args!.p_hashes.map((hash) => ({
            hash,
            image: (images[hash] ?? blank).toString('base64'),
          })),
          error: null,
        };
      },
    } as unknown as SupabaseClient;
    const blanks = (from: number, to: number) =>
      Array.from({ length: to - from }, (_, i) => 'blank' + (from + i));
    listings = [listing('1', ['original', ...blanks(0, 990)])];
    expect(await similarPhotoSignals(client, [])).toEqual([]);
    listings = [
      listing('1', ['original']),
      listing('2', [...blanks(990, 1010), 'copy']),
    ];
    expect(await similarPhotoSignals(client, [])).toHaveLength(1);
    expect(reads.filter((hash) => hash === 'original')).toHaveLength(1);
  });

  it('keeps a review intact across eviction by a concurrent reviewer', async () => {
    const photo = await scene(4);
    const copy = await sharp(photo).flop().png().toBuffer();
    const cache = new Map<string, PhotoPrint | null>();
    cache.set('original', await photoPrint(photo));
    for (let i = 0; i < 998; i++) cache.set('blank' + i, null);
    const review = (listings: Candidate[], overlap = false) =>
      ({
        rpc: async (name: string, args?: { p_hashes: string[] }) => {
          if (name === 'list_photo_review_candidates')
            return { data: listings, error: null };
          if (overlap) {
            expect(args!.p_hashes).toEqual(['copy']);
            const other = review([listing('3', ['other1', 'other2'])]);
            await similarPhotoSignals(other, [], cache);
            expect(cache.has('original')).toBe(false);
          }
          return {
            data: args!.p_hashes.map((hash) => ({
              hash,
              image: copy.toString('base64'),
            })),
            error: null,
          };
        },
      }) as unknown as SupabaseClient;
    const client = review(
      [listing('1', ['original']), listing('2', ['copy'])],
      true,
    );
    expect(await similarPhotoSignals(client, [], cache)).toHaveLength(1);
    expect(cache.size).toBe(1000);
  });

  it('needs two alike photos, or one plus matching details', async () => {
    const prints = new Map<string, PhotoPrint | null>([
      ['a', await photoPrint(await scene(1))],
      ['b', await photoPrint(await scene(2))],
    ]);
    const pairs = (x: Candidate, y: Candidate) =>
      duplicatePairs([x, y], prints, []).length;
    expect(pairs(listing('1', ['a']), listing('2', ['a']))).toBe(1);
    expect(pairs(listing('1', ['a']), listing('2', ['a'], 200))).toBe(0);
    expect(pairs(listing('1', ['a', 'b']), listing('2', ['a', 'b'], 200))).toBe(
      1,
    );
    const sameOwner = { ...listing('2', ['a', 'b'], 200), ownerId: '1' };
    expect(pairs(listing('1', ['a', 'b']), sameOwner)).toBe(0);
    expect(
      duplicatePairs([listing('1', ['a']), listing('2', ['a'])], prints, [
        { first: { id: '2' }, second: { id: '1' } },
      ]),
    ).toHaveLength(0);
  });
});
