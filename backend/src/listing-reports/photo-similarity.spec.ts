import sharp from 'sharp';
import {
  duplicatePairs,
  looksAlike,
  photoPrint,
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
