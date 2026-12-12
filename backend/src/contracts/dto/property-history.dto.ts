import { ApiProperty } from '@nestjs/swagger';

const kinds = ['check_in', 'check_out', 'routine', 'repair_completed'] as const;

export class PropertyHistoryEventDto {
  @ApiProperty({ enum: kinds })
  kind!: (typeof kinds)[number];

  @ApiProperty({ format: 'date-time' })
  recordedAt!: string;
}

export class PropertyHistoryDto {
  @ApiProperty({ type: [PropertyHistoryEventDto], maxItems: 20 })
  items!: PropertyHistoryEventDto[];
}
