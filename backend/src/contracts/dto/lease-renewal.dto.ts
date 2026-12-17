import { ApiProperty, OmitType } from '@nestjs/swagger';
import { IsDateString, IsIn, Matches } from 'class-validator';
import { OfferTermsDto } from '../../offers/dto/offer.dto';

const decisions = ['agreed', 'declined'] as const;

export class ProposeLeaseRenewalDto extends OmitType(OfferTermsDto, [
  'notes',
  'endsOn',
] as const) {
  @ApiProperty({ format: 'date' })
  @Matches(/^(?!0000)\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  expectedEnd!: string;

  @ApiProperty({ format: 'date' })
  @Matches(/^(?!0000)\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  endsOn!: string;
}

export class RespondToLeaseRenewalDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];
}

export class LeaseRenewalReceiptDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
}

export class LeaseRenewalProposalDto extends LeaseRenewalReceiptDto {
  @ApiProperty({ format: 'uuid' })
  proposedBy!: string;
  @ApiProperty({ enum: ['pending', ...decisions] })
  status!: 'pending' | (typeof decisions)[number];
  @ApiProperty({ example: '350.251' })
  monthlyRentJod!: string;
  @ApiProperty({ format: 'date' })
  startsOn!: string;
  @ApiProperty({ format: 'date' })
  endsOn!: string;
}

export class LeaseRenewalStateDto {
  @ApiProperty()
  canPropose!: boolean;
  @ApiProperty()
  canRespond!: boolean;
  @ApiProperty({ type: LeaseRenewalProposalDto, nullable: true })
  proposal!: LeaseRenewalProposalDto | null;
}
