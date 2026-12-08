import { BadRequestException } from '@nestjs/common';
import sharp from 'sharp';
import {
  listingPhotoOutputLimit,
  processListingPhoto,
} from './process-listing-photo';

const fixture = {
  create: {
    width: 2000,
    height: 1500,
    channels: 3 as const,
    background: 'blue',
  },
};

describe('listing photo processing', () => {
  it('decodes, downsizes, re-encodes, and removes original metadata', async () => {
    const input = await sharp(fixture)
      .withExif({ IFD0: { Artist: 'Synthetic private author' } })
      .jpeg()
      .toBuffer();
    expect((await sharp(input).metadata()).exif).toBeDefined();
    const output = await processListingPhoto(input, 'image/jpeg');
    const metadata = await sharp(output).metadata();
    expect(metadata).toMatchObject({
      format: 'webp',
      width: 1600,
      height: 1200,
    });
    expect(metadata.exif).toBeUndefined();
    expect(output.length).toBeLessThanOrEqual(listingPhotoOutputLimit);
  });

  it('rejects a wrong declared format and a malformed image', async () => {
    const png = await sharp(fixture).png().toBuffer();
    await expect(processListingPhoto(png, 'image/jpeg')).rejects.toBeInstanceOf(
      BadRequestException,
    );
    await expect(
      processListingPhoto(png.subarray(0, 20), 'image/png'),
    ).rejects.toBeInstanceOf(BadRequestException);
  });
});
