import { BadRequestException } from '@nestjs/common';
import sharp from 'sharp';

export const listingPhotoSourceLimit = 5 * 1024 * 1024;
export const listingPhotoOutputLimit = 512 * 1024;
const pixelLimit = 24_000_000;
const jpegHeader = Buffer.from('ffd8ff', 'hex');
const pngHeader = Buffer.from('89504e470d0a1a0a', 'hex');

export async function processListingPhoto(
  bytes: Buffer,
  contentType: 'image/jpeg' | 'image/png',
): Promise<Buffer> {
  const expectedFormat = contentType === 'image/jpeg' ? 'jpeg' : 'png';
  const header = contentType === 'image/jpeg' ? jpegHeader : pngHeader;
  if (
    bytes.length > listingPhotoSourceLimit ||
    !bytes.subarray(0, header.length).equals(header)
  ) {
    throw new BadRequestException('Unsupported listing image');
  }
  try {
    const image = sharp(bytes, {
      limitInputPixels: pixelLimit,
      failOn: 'warning',
    });
    const metadata = await image.metadata();
    if (metadata.format !== expectedFormat || (metadata.pages ?? 1) !== 1) {
      throw new BadRequestException('Unsupported listing image');
    }
    // Sharp strips metadata by default. Apply orientation before discarding it.
    for (const width of [1600, 1024, 640]) {
      const result = await image
        .clone()
        .autoOrient()
        .resize({
          width,
          height: width,
          fit: 'inside',
          withoutEnlargement: true,
        })
        .webp({ quality: 78 })
        .timeout({ seconds: 5 })
        .toBuffer();
      if (result.length <= listingPhotoOutputLimit) return result;
    }
  } catch {
    throw new BadRequestException('Unsupported listing image');
  }
  throw new BadRequestException('Unsupported listing image');
}
export async function readQuarantineBytes(
  source: ReadableStream<Uint8Array>,
): Promise<Buffer> {
  const reader = source.getReader();
  const chunks: Buffer[] = [];
  let size = 0;
  try {
    for (;;) {
      const { value, done } = await reader.read();
      if (done) return Buffer.concat(chunks, size);
      size += value.byteLength;
      if (size > listingPhotoSourceLimit)
        throw new BadRequestException('Unsupported image');
      chunks.push(Buffer.from(value));
    }
  } finally {
    await reader.cancel().catch(() => undefined);
  }
}
