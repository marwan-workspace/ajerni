import { ApiProperty } from '@nestjs/swagger';
import { Equals, IsUUID, Matches } from 'class-validator';

export class FrozenVersionDigestDto {
  @ApiProperty({ pattern: '^[0-9a-f]{64}$' })
  @Matches(/^[0-9a-f]{64}$/)
  expectedSha256!: string;
}

export class ConfirmDemoSignatureDto extends FrozenVersionDigestDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  challengeId!: string;

  @ApiProperty({ pattern: '^[0-9]{6}$' })
  @Matches(/^[0-9]{6}$/)
  code!: string;

  @ApiProperty({ enum: [true] })
  @Equals(true)
  consent!: true;
}

export class DemoDocumentDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ pattern: '^[0-9a-f]{64}$' })
  sha256!: string;
}

export class DemoSigningChallengeDto {
  @ApiProperty({ format: 'uuid' })
  challengeId!: string;
}

export class DemoSigningStatusDto {
  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  yourSignedAt!: string | null;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  otherSignedAt!: string | null;
}
