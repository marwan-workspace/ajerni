import { ApiProperty, OmitType } from '@nestjs/swagger';
import { IsUUID } from 'class-validator';
import { OfferTermsDto } from '../../offers/dto/offer.dto';

export class ProposeContractVersionDto extends OmitType(OfferTermsDto, [
  'notes',
] as const) {
  @ApiProperty({
    format: 'uuid',
    description: 'Latest version as seen before editing',
  })
  @IsUUID()
  expectedVersionId!: string;
}
