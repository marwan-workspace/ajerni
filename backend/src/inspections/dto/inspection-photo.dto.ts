import { ApiProperty } from '@nestjs/swagger';

export class InspectionPhotoDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ minimum: 1, maximum: 8 })
  position!: number;
}

export class InspectionPhotosDto {
  @ApiProperty({ type: [InspectionPhotoDto] })
  items!: InspectionPhotoDto[];

  @ApiProperty({ type: [InspectionPhotoDto] })
  pending!: InspectionPhotoDto[];

  @ApiProperty()
  canUpload!: boolean;
}
