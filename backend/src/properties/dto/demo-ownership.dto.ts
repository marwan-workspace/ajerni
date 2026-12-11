import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

const scenarios = ['sample_match', 'sample_incomplete'] as const;
const decisions = ['demo_approved', 'demo_declined'] as const;

export class SubmitDemoOwnershipDto {
  @ApiProperty({ enum: scenarios })
  @IsIn(scenarios)
  scenario!: (typeof scenarios)[number];
}

export class DecideDemoOwnershipDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];
}

export class DemoOwnershipCaseDto extends SubmitDemoOwnershipDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ format: 'uuid' })
  listingId!: string;

  @ApiProperty({ enum: ['pending', ...decisions] })
  status!: 'pending' | (typeof decisions)[number];
}

export class DemoOwnershipStateDto {
  @ApiProperty({ type: DemoOwnershipCaseDto, nullable: true })
  request!: DemoOwnershipCaseDto | null;
}

export class DemoOwnershipQueueDto {
  @ApiProperty({ type: [DemoOwnershipCaseDto] })
  items!: DemoOwnershipCaseDto[];
}
