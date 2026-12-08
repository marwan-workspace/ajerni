import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import {
  listingPhotoOutputLimit,
  processListingPhoto,
  readQuarantineBytes,
} from '../properties/process-listing-photo';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import { evidenceBucket } from './dto/evidence-upload.dto';
import type { EvidenceUploadReceiptDto } from './dto/evidence-upload.dto';
import type { InspectionPhotosDto } from './dto/inspection-photo.dto';
import { InspectionEvidenceService } from './inspection-evidence.service';

@Injectable()
export class InspectionPhotosService {
  private inFlight = 0;

  constructor(
    private readonly supabase: SupabaseService,
    private readonly evidence: InspectionEvidenceService,
  ) {}

  async list(
    user: AuthenticatedUser,
    id: string,
  ): Promise<InspectionPhotosDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('list_inspection_photos', { p_inspection_id: id })
      .overrideTypes<unknown, { merge: false }>();
    if (
      error ||
      !data ||
      typeof data !== 'object' ||
      !('items' in data) ||
      !Array.isArray(data.items) ||
      !('pending' in data) ||
      !Array.isArray(data.pending) ||
      !('canUpload' in data) ||
      typeof data.canUpload !== 'boolean'
    ) {
      throwDataApiError(error);
    }
    return data as InspectionPhotosDto;
  }

  async read(
    user: AuthenticatedUser,
    id: string,
    photoId: string,
  ): Promise<Buffer> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_inspection_photo', { p_inspection_id: id, p_id: photoId });
    if (error) throwDataApiError(error);
    if (data === null) throw new NotFoundException('Photo not found');
    if (typeof data !== 'string' || data.length > 710_000)
      throwDataApiError(null);
    const photo = Buffer.from(data, 'base64');
    if (!photo.length || photo.length > listingPhotoOutputLimit)
      throwDataApiError(null);
    return photo;
  }

  async finish(
    user: AuthenticatedUser,
    id: string,
    photoId: string,
  ): Promise<EvidenceUploadReceiptDto> {
    const receipt = await this.evidence.getReceipt(user, id, photoId);
    if (receipt.status === 'processed') return receipt;
    if (receipt.status === 'rejected')
      throw new BadRequestException('Unsupported inspection image');
    if (receipt.status !== 'quarantined')
      throw new ConflictException('Evidence upload is unavailable');
    if (this.inFlight >= 2)
      throw new ServiceUnavailableException('Image processor is busy');
    this.inFlight++;
    try {
      const admin = this.supabase.getAdminClient();
      const bucket = admin.storage.from(evidenceBucket);
      const { data: raw, error: downloadError } = await bucket
        .download(receipt.objectPath, {}, { signal: AbortSignal.timeout(8000) })
        .asStream();
      if (downloadError || !raw) {
        const latest = await this.evidence.getReceipt(user, id, photoId);
        if (latest.status === 'processed') return latest;
        if (latest.status === 'rejected')
          throw new BadRequestException('Unsupported inspection image');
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
        .rpc('finish_inspection_photo', {
          p_actor: user.id,
          p_inspection_id: id,
          p_id: photoId,
          p_webp: webp?.toString('base64') ?? null,
        })
        .abortSignal(AbortSignal.timeout(8000));
      if (error) throwDataApiError(error);
      if (data !== 'processed' && data !== 'rejected') {
        throw new ConflictException('Evidence upload is unavailable');
      }
      // The database closes the raw upload before deletion. The cleanup job retries failures.
      await bucket.remove([receipt.objectPath]).catch(() => undefined);
      if (data === 'rejected')
        throw new BadRequestException('Unsupported inspection image');
      return this.evidence.getReceipt(user, id, photoId);
    } finally {
      this.inFlight--;
    }
  }
}
