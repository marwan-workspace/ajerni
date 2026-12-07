import { Injectable } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import {
  evidenceBucket,
  evidenceContentTypes,
  evidenceStates,
} from './dto/evidence-upload.dto';
import type {
  EvidenceUploadReceiptDto,
  ReserveEvidenceUploadDto,
} from './dto/evidence-upload.dto';

function receipt(value: unknown): EvidenceUploadReceiptDto | null {
  if (!value || typeof value !== 'object') return null;
  const result: Partial<Record<keyof EvidenceUploadReceiptDto, unknown>> =
    value;
  const status = evidenceStates.find((state) => state === result.status);
  const contentType = evidenceContentTypes.find(
    (type) => type === result.contentType,
  );
  if (
    !status ||
    !contentType ||
    result.bucket !== evidenceBucket ||
    typeof result.id !== 'string' ||
    typeof result.inspectionId !== 'string' ||
    typeof result.objectPath !== 'string' ||
    typeof result.expiresAt !== 'string'
  )
    return null;
  return {
    id: result.id,
    inspectionId: result.inspectionId,
    bucket: evidenceBucket,
    objectPath: result.objectPath,
    contentType,
    expiresAt: result.expiresAt,
    status,
  };
}

@Injectable()
export class InspectionEvidenceService {
  constructor(private readonly supabase: SupabaseService) {}

  async reserve(
    user: AuthenticatedUser,
    inspectionId: string,
    requestId: string,
    input: ReserveEvidenceUploadDto,
  ): Promise<EvidenceUploadReceiptDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('reserve_inspection_evidence', {
        p_inspection_id: inspectionId,
        p_request_id: requestId,
        p_content_type: input.contentType,
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.getReceipt(user, inspectionId, data);
  }

  async getReceipt(
    user: AuthenticatedUser,
    inspectionId: string,
    id: string,
  ): Promise<EvidenceUploadReceiptDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('inspection_evidence_receipt', {
        p_inspection_id: inspectionId,
        p_upload_id: id,
      });
    const result = error ? null : receipt(data);
    if (!result) throwDataApiError(error);
    return result;
  }
}
