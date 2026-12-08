import {
  BadRequestException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { createHash } from 'node:crypto';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import {
  listingPhotoOutputLimit,
  processListingPhoto,
} from '../properties/process-listing-photo';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import {
  type AddMaintenancePhotoDto,
  type MaintenancePhotosDto,
  maintenancePhotoSourceLimit,
} from './maintenance-photos.dto';

@Injectable()
export class MaintenancePhotosService {
  private inFlight = 0;

  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    id: string,
  ): Promise<MaintenancePhotosDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('list_maintenance_photos', { p_id: id })
      .overrideTypes<unknown, { merge: false }>();
    if (
      error ||
      !data ||
      typeof data !== 'object' ||
      !('canUpload' in data) ||
      typeof data.canUpload !== 'boolean' ||
      !('items' in data) ||
      !Array.isArray(data.items)
    ) {
      throwDataApiError(error);
    }
    return data as MaintenancePhotosDto;
  }

  async read(
    user: AuthenticatedUser,
    id: string,
    photoId: string,
  ): Promise<Buffer> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_maintenance_photo', { p_id: id, p_photo: photoId });
    if (error) throwDataApiError(error);
    if (data === null) throw new NotFoundException('Photo not found');
    if (typeof data !== 'string' || data.length > 710000)
      throwDataApiError(null);
    const bytes = Buffer.from(data, 'base64');
    if (!bytes.length || bytes.length > listingPhotoOutputLimit)
      throwDataApiError(null);
    return bytes;
  }

  async add(
    user: AuthenticatedUser,
    id: string,
    key: string,
    input: AddMaintenancePhotoDto,
  ) {
    const bytes = Buffer.from(input.image, 'base64');
    if (!bytes.length || bytes.length > maintenancePhotoSourceLimit) {
      throw new BadRequestException('Unsupported maintenance photo size');
    }
    const hash = createHash('sha256')
      .update(input.contentType)
      .update(bytes)
      .digest('hex');
    const request = { p_id: id, p_key: key, p_hash: hash };
    const { data: prior, error: prepareError } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('prepare_maintenance_photo', request);
    if (prepareError) throwDataApiError(prepareError);
    if (typeof prior === 'string') return { id: prior };
    if (prior !== null) throwDataApiError(null);

    if (this.inFlight >= 2)
      throw new ServiceUnavailableException('Image processor is busy');
    this.inFlight++;
    try {
      const webp = await processListingPhoto(bytes, input.contentType);
      const { data, error } = await this.supabase
        .getAdminClient()
        .rpc('store_maintenance_photo', {
          ...request,
          p_actor: user.id,
          p_webp: webp.toString('base64'),
        })
        .abortSignal(AbortSignal.timeout(8000));
      if (error || typeof data !== 'string') throwDataApiError(error);
      return { id: data };
    } finally {
      this.inFlight--;
    }
  }
}
