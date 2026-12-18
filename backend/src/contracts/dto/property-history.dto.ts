import { ApiProperty } from '@nestjs/swagger';

export const propertyHistoryKinds = [
  'check_in',
  'check_out',
  'routine',
  'repair_completed',
] as const;

export class PropertyHistoryEventDto {
  @ApiProperty({ enum: propertyHistoryKinds })
  kind!: (typeof propertyHistoryKinds)[number];

  @ApiProperty({ format: 'date-time' })
  recordedAt!: string;
}

export class PropertyHistoryDto {
  @ApiProperty({ type: [PropertyHistoryEventDto], maxItems: 20 })
  items!: PropertyHistoryEventDto[];
}
