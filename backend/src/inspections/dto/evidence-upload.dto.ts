import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

export const evidenceContentTypes = ['image/jpeg', 'image/png'] as const;
export const evidenceStates = [
  'reserved',
  'expired',
  'closed',
  'quarantined',
  'processed',
  'rejected',
] as const;
export const evidenceBucket = 'inspection-evidence-quarantine';

export class ReserveEvidenceUploadDto {
  @ApiProperty({ enum: evidenceContentTypes })
  @IsIn(evidenceContentTypes)
  contentType!: (typeof evidenceContentTypes)[number];
}

export class EvidenceUploadReceiptDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ format: 'uuid' })
  inspectionId!: string;

  @ApiProperty({ enum: [evidenceBucket] })
  bucket!: typeof evidenceBucket;

  @ApiProperty({
    description:
      'Exact object key for authenticated standard upload, never a signed URL',
  })
  objectPath!: string;

  @ApiProperty({ enum: evidenceContentTypes })
  contentType!: (typeof evidenceContentTypes)[number];

  @ApiProperty({ format: 'date-time' })
  expiresAt!: string;

  @ApiProperty({ enum: evidenceStates })
  status!: (typeof evidenceStates)[number];
}
