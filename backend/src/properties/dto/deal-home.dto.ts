import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { JodPrice } from './public-property.dto';

export class DealHome {
  @ApiProperty() id!: string;
  @ApiProperty() title!: string;
  @ApiProperty() city!: string;
  @ApiPropertyOptional() neighborhood?: string;
  @ApiPropertyOptional() bedrooms?: number;
  @ApiPropertyOptional() bathrooms?: number;
  @ApiPropertyOptional() areaSqm?: number;
  @ApiPropertyOptional({ type: JodPrice }) monthlyRent?: JodPrice;
  @ApiPropertyOptional({ description: 'Cover photo, base64 WebP' })
  cover?: string;
}
