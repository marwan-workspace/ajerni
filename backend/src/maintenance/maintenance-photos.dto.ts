import { ApiProperty } from '@nestjs/swagger';
import { IsBase64, IsIn, MaxLength, MinLength } from 'class-validator';
import { listingPhotoTypes } from '../properties/dto/listing-photo-upload.dto';

export const maintenancePhotoSourceLimit = 512 * 1024;
const encodedLimit = Math.ceil(maintenancePhotoSourceLimit / 3) * 4;

export class AddMaintenancePhotoDto {
  @ApiProperty({ enum: listingPhotoTypes })
  @IsIn(listingPhotoTypes)
  contentType!: (typeof listingPhotoTypes)[number];

  @ApiProperty({ format: 'byte', maxLength: encodedLimit })
  @MinLength(4)
  @MaxLength(encodedLimit)
  @IsBase64()
  image!: string;
}

export class MaintenancePhotoIdDto {
  @ApiProperty({ format: 'uuid' }) id!: string;
}

export class MaintenancePhotoDto extends MaintenancePhotoIdDto {
  @ApiProperty({ minimum: 1, maximum: 8 }) position!: number;
  @ApiProperty({ format: 'date-time' }) createdAt!: string;
}

export class MaintenancePhotosDto {
  @ApiProperty() canUpload!: boolean;
  @ApiProperty({ type: [MaintenancePhotoDto] }) items!: MaintenancePhotoDto[];
}
