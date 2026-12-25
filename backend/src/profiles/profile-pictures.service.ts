import {
  BadRequestException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import sharp from 'sharp';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import {
  type AddMaintenancePhotoDto,
  maintenancePhotoSourceLimit,
} from '../maintenance/maintenance-photos.dto';
import { processListingPhoto } from '../properties/process-listing-photo';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';

const pictureSize = 384;

/** Account pictures: private to the person and to people they chat with. */
@Injectable()
export class ProfilePicturesService {
  private inFlight = 0;

  constructor(private readonly supabase: SupabaseService) {}

  async read(user: AuthenticatedUser, id: string): Promise<Buffer> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_profile_picture', { p_profile: id });
    if (error) throwDataApiError(error);
    if (data === null) throw new NotFoundException('Picture not found');
    if (typeof data !== 'string') throwDataApiError(null);
    return Buffer.from(data, 'base64');
  }

  async save(
    user: AuthenticatedUser,
    input: AddMaintenancePhotoDto,
  ): Promise<void> {
    const bytes = Buffer.from(input.image, 'base64');
    if (!bytes.length || bytes.length > maintenancePhotoSourceLimit) {
      throw new BadRequestException('Unsupported picture size');
    }
    if (this.inFlight >= 2)
      throw new ServiceUnavailableException('Image processor is busy');
    this.inFlight++;
    try {
      // Validates the file and drops its metadata, such as where it was taken.
      const photo = await processListingPhoto(bytes, input.contentType);
      const webp = await sharp(photo)
        .resize(pictureSize, pictureSize, { fit: 'cover' })
        .webp({ quality: 80 })
        .toBuffer();
      // Only the server may store a picture, always under the verified caller.
      const { error } = await this.supabase
        .getAdminClient()
        .rpc('store_profile_picture', {
          p_actor: user.id,
          p_webp: webp.toString('base64'),
        })
        .abortSignal(AbortSignal.timeout(8000));
      if (error) throwDataApiError(error);
    } finally {
      this.inFlight--;
    }
  }

  async remove(user: AuthenticatedUser): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('remove_my_profile_picture');
    if (error) throwDataApiError(error);
  }
}
