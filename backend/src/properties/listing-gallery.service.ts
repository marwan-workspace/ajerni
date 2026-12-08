import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  ListingGalleryDto,
  ListingPhotoDto,
} from './dto/listing-gallery.dto';
import { listingPhotoBucket } from './dto/listing-photo-upload.dto';
import { ListingPhotosService } from './listing-photos.service';
import {
  listingPhotoOutputLimit,
  listingPhotoSourceLimit,
  processListingPhoto,
} from './process-listing-photo';

async function readQuarantineBytes(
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
        throw new BadRequestException('Unsupported listing image');
      chunks.push(Buffer.from(value));
    }
  } finally {
    await reader.cancel().catch(() => undefined);
  }
}

@Injectable()
export class ListingGalleryService {
  private inFlight = 0;

  constructor(
    private readonly supabase: SupabaseService,
    private readonly uploads: ListingPhotosService,
  ) {}

  async list(
    propertyId: string,
    user?: AuthenticatedUser,
  ): Promise<ListingGalleryDto> {
    const client = user
      ? this.supabase.getUserClient(user.accessToken)
      : this.supabase.getPublicClient();
    const { data, error } = await client
      .rpc('list_listing_photos', {
        p_property_id: propertyId,
        p_owner_view: Boolean(user),
      })
      .returns<ListingPhotoDto[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return { items: data };
  }

  async read(
    propertyId: string,
    photoId: string,
    user?: AuthenticatedUser,
  ): Promise<Buffer> {
    const client = user
      ? this.supabase.getUserClient(user.accessToken)
      : this.supabase.getPublicClient();
    const { data, error } = await client.rpc('read_listing_photo', {
      p_property_id: propertyId,
      p_photo_id: photoId,
      p_owner_view: Boolean(user),
    });
    if (error) throwDataApiError(error);
    if (data === null) throw new NotFoundException('Photo not found');
    if (typeof data !== 'string' || data.length > 710_000)
      throwDataApiError(null);
    const result = Buffer.from(data, 'base64');
    if (!result.length || result.length > listingPhotoOutputLimit)
      throwDataApiError(null);
    return result;
  }

  async finish(
    user: AuthenticatedUser,
    propertyId: string,
    uploadId: string,
  ): Promise<ListingPhotoDto> {
    const findCommitted = async () =>
      (await this.list(propertyId, user)).items.find(
        (item) => item.id === uploadId.toLowerCase(),
      );
    const existing = await findCommitted();
    if (existing) return existing;
    const receipt = await this.uploads.getReceipt(user, propertyId, uploadId);
    if (receipt.status !== 'quarantined') {
      const committed = await findCommitted();
      if (committed) return committed;
      throw new ConflictException('Upload is unavailable');
    }
    if (this.inFlight >= 2)
      throw new ServiceUnavailableException('Image processor is busy');
    this.inFlight++;
    try {
      const admin = this.supabase.getAdminClient();
      const bucket = admin.storage.from(listingPhotoBucket);
      const { data: raw, error: downloadError } = await bucket
        .download(receipt.objectPath, {}, { signal: AbortSignal.timeout(8000) })
        .asStream();
      if (downloadError || !raw) {
        const committed = await findCommitted();
        if (committed) return committed;
        throw new ServiceUnavailableException(
          'Quarantined image is unavailable',
        );
      }

      let webp: Buffer | undefined;
      try {
        webp = await processListingPhoto(
          await readQuarantineBytes(raw),
          receipt.contentType,
        );
      } catch (error) {
        if (!(error instanceof BadRequestException)) throw error;
      }
      const { data, error } = await admin
        .rpc('finish_listing_photo', {
          p_actor: user.id,
          p_property_id: propertyId,
          p_photo_id: uploadId,
          p_webp: webp?.toString('base64') ?? null,
        })
        .abortSignal(AbortSignal.timeout(8000))
        .overrideTypes<unknown, { merge: false }>();
      if (error) throwDataApiError(error);

      // The committed closure prevents another client upload. A failed deletion
      // can be retried by the storage cleanup operation without unpublishing.
      await bucket.remove([receipt.objectPath]).catch(() => undefined);
      if (!data) throw new BadRequestException('Unsupported listing image');
      if (
        typeof data !== 'object' ||
        !('id' in data) ||
        !('position' in data) ||
        !('caption' in data) ||
        data.id !== receipt.id ||
        typeof data.position !== 'number' ||
        typeof data.caption !== 'string'
      ) {
        throwDataApiError(null);
      }
      return { id: receipt.id, position: data.position, caption: data.caption };
    } finally {
      this.inFlight--;
    }
  }

  async setCaption(
    user: AuthenticatedUser,
    propertyId: string,
    photoId: string,
    caption: string,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('set_listing_photo_caption', {
        p_property_id: propertyId,
        p_photo_id: photoId,
        p_caption: caption,
      });
    if (error) throwDataApiError(error);
  }

  async order(
    user: AuthenticatedUser,
    propertyId: string,
    ids: string[],
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('order_listing_photos', {
        p_property_id: propertyId,
        p_ids: ids,
      });
    if (error) throwDataApiError(error);
  }

  async remove(
    user: AuthenticatedUser,
    propertyId: string,
    photoId: string,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('delete_listing_photo', {
        p_property_id: propertyId,
        p_photo_id: photoId,
      });
    if (error) throwDataApiError(error);
  }
}
