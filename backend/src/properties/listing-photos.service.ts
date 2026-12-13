import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import {
  listingPhotoBucket,
  listingPhotoStates,
  listingPhotoTypes,
} from './dto/listing-photo-upload.dto';
import type {
  ListingPhotoReceiptDto,
  ReserveListingPhotoDto,
} from './dto/listing-photo-upload.dto';

@Injectable()
export class ListingPhotosService {
  constructor(private readonly supabase: SupabaseService) {}

  async reserve(
    user: AuthenticatedUser,
    propertyId: string,
    requestId: string,
    input: ReserveListingPhotoDto,
  ): Promise<ListingPhotoReceiptDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('reserve_listing_photo', {
        p_property_id: propertyId,
        p_request_id: requestId,
        p_content_type: input.contentType,
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.getReceipt(user, propertyId, data);
  }

  async getReceipt(
    user: AuthenticatedUser,
    propertyId: string,
    uploadId: string,
  ): Promise<ListingPhotoReceiptDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('listing_photo_receipt', {
        p_property_id: propertyId,
        p_upload_id: uploadId,
      });
    if (error) throwDataApiError(error);
    if (data === null) throw new NotFoundException('Resource not found');

    if (typeof data !== 'object') throwDataApiError(null);
    const canonicalUploadId = uploadId.toLowerCase();
    const canonicalPropertyId = propertyId.toLowerCase();
    const receipt: Partial<Record<keyof ListingPhotoReceiptDto, unknown>> =
      data;
    const status = listingPhotoStates.find((value) => value === receipt.status);
    const contentType = listingPhotoTypes.find(
      (value) => value === receipt.contentType,
    );
    if (
      !status ||
      !contentType ||
      receipt.bucket !== listingPhotoBucket ||
      receipt.id !== canonicalUploadId ||
      receipt.propertyId !== canonicalPropertyId ||
      typeof receipt.objectPath !== 'string' ||
      typeof receipt.expiresAt !== 'string'
    )
      throwDataApiError(null);
    return {
      id: canonicalUploadId,
      propertyId: canonicalPropertyId,
      bucket: listingPhotoBucket,
      objectPath: receipt.objectPath,
      contentType,
      expiresAt: receipt.expiresAt,
      status,
    };
  }
}
