import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

const scenarios = ['sample_match', 'sample_incomplete'] as const;
const decisions = ['demo_approved', 'demo_declined'] as const;

export class SubmitDemoIdentityDto {
  @ApiProperty({ enum: scenarios })
  @IsIn(scenarios)
  scenario!: (typeof scenarios)[number];
}

export class DecideDemoIdentityDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];
}

export class DemoIdentityCaseDto extends SubmitDemoIdentityDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ enum: ['pending', ...decisions] })
  status!: 'pending' | (typeof decisions)[number];
}

export class DemoIdentityStateDto {
  @ApiProperty()
  canReview!: boolean;
  @ApiProperty({ type: DemoIdentityCaseDto, nullable: true })
  request!: DemoIdentityCaseDto | null;
}

export class DemoIdentityQueueDto {
  @ApiProperty({ type: [DemoIdentityCaseDto] })
  items!: DemoIdentityCaseDto[];
}
