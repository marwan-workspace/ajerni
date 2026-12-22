import { ApiProperty } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsString, Length, Matches } from 'class-validator';

export class ProvisionProfileDto {
  @ApiProperty({ minLength: 1, maxLength: 150 })
  @Transform(({ value }) => (typeof value === 'string' ? value.trim() : value))
  @IsString()
  @Length(1, 150)
  fullName!: string;
}

export class RenameProfileDto {
  @ApiProperty({ minLength: 1, maxLength: 150 })
  @Transform(({ value }) => (typeof value === 'string' ? value.trim() : value))
  @IsString()
  @Length(1, 150)
  @Matches(/^\P{Cc}+$/u)
  fullName!: string;
}

export class ProfileDetailsDto extends RenameProfileDto {
  @ApiProperty({ pattern: '^(?:[+]9627[789][0-9]{7})?$' })
  @IsString()
  @Matches(/^(?:[+]9627[789][0-9]{7})?$/)
  mobile!: string;

  @ApiProperty({ maxLength: 80 })
  @IsString()
  @Length(0, 80)
  @Matches(/^\P{Cc}*$/u)
  city!: string;
}

export class ProfileMeResponse {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty()
  full_name!: string;

  @ApiProperty({ enum: ['tenant', 'lessor', 'admin'] })
  role!: 'tenant' | 'lessor' | 'admin';

  @ApiProperty({ type: String, nullable: true })
  avatar_url!: string | null;

  @ApiProperty()
  is_verified!: boolean;

  @ApiProperty({ format: 'date-time' })
  created_at!: string;
}
