import { ApiProperty } from '@nestjs/swagger';
import { IsUUID } from 'class-validator';

export class DraftFromOfferDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  offerId!: string;
}

export class ContractSummaryDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ format: 'uuid' })
  propertyId!: string;
  @ApiProperty({ format: 'uuid' })
  lessorId!: string;
  @ApiProperty({ format: 'uuid' })
  tenantId!: string;
  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  offerId!: string | null;
  @ApiProperty({ type: Number, nullable: true })
  acceptedOfferRevision!: number | null;
  @ApiProperty({ enum: ['rent', 'sale', 'both'] })
  agreementType!: 'rent' | 'sale' | 'both';
  @ApiProperty({ type: String, nullable: true, example: '350.250' })
  monthlyRentJod!: string | null;
  @ApiProperty({ format: 'date' })
  startsOn!: string;
  @ApiProperty({ type: String, format: 'date', nullable: true })
  endsOn!: string | null;
  @ApiProperty({
    enum: [
      'draft',
      'pending_signatures',
      'active',
      'completed',
      'disputed',
      'terminated',
    ],
  })
  status!:
    | 'draft'
    | 'pending_signatures'
    | 'active'
    | 'completed'
    | 'disputed'
    | 'terminated';
  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
}

export class AgreementPreviewTextDto {
  @ApiProperty()
  title!: string;

  @ApiProperty()
  body!: string;
}

export class AgreementPreviewSectionDto {
  @ApiProperty({ type: AgreementPreviewTextDto })
  en!: AgreementPreviewTextDto;

  @ApiProperty({ type: AgreementPreviewTextDto })
  ar!: AgreementPreviewTextDto;
}

export class AgreementPreviewDto {
  @ApiProperty({ example: 'residential-rental-demo-v1' })
  templateId!: string;

  @ApiProperty({ type: [AgreementPreviewSectionDto] })
  sections!: AgreementPreviewSectionDto[];
}

export class ContractVersionDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty()
  version!: number;
  @ApiProperty({ format: 'uuid' })
  sourceOfferId!: string;
  @ApiProperty()
  sourceOfferRevision!: number;
  @ApiProperty({ example: '350.250' })
  monthlyRentJod!: string;
  @ApiProperty({ format: 'date' })
  startsOn!: string;
  @ApiProperty({ type: String, format: 'date', nullable: true })
  endsOn!: string | null;
  @ApiProperty({ format: 'uuid' })
  createdBy!: string;
  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
  @ApiProperty({ type: AgreementPreviewDto, nullable: true })
  agreementPreview!: AgreementPreviewDto | null;
}

export class ContractDetailDto extends ContractSummaryDto {
  @ApiProperty({ type: [ContractVersionDto] })
  versions!: ContractVersionDto[];
}

export class ContractPageDto {
  @ApiProperty({ type: [ContractSummaryDto] })
  items!: ContractSummaryDto[];
  @ApiProperty({ type: String, nullable: true })
  nextCursor!: string | null;
}
