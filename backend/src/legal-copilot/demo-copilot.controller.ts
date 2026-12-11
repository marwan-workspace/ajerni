import {
  Body,
  Controller,
  Header,
  HttpCode,
  NotFoundException,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsString, Length, Matches } from 'class-validator';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import {
  getSupabaseOrigin,
  LOCAL_SUPABASE_ORIGIN,
} from '../supabase/supabase-origin';
import { demoPassages } from './demo-handbook';

class QuestionDto {
  @ApiProperty({ enum: ['en', 'ar'] })
  @IsIn(['en', 'ar'])
  language!: 'en' | 'ar';

  @ApiProperty({ minLength: 1, maxLength: 240 })
  @IsString()
  @Length(1, 240)
  @Matches(/\S/)
  question!: string;
}

class CitationDto {
  @ApiProperty()
  sourceId!: string;
  @ApiProperty()
  version!: string;
  @ApiProperty()
  section!: string;
  @ApiProperty()
  excerpt!: string;
}

class LookupDto {
  @ApiProperty({ enum: ['insufficient_evidence', 'matched'] })
  status!: 'insufficient_evidence' | 'matched';
  @ApiProperty({ example: true })
  synthetic!: boolean;
  @ApiPropertyOptional({ type: CitationDto })
  source?: CitationDto;
}

@ApiTags('Fictional source lookup')
@ApiBearerAuth()
@UseGuards(SupabaseAuthGuard)
@Controller('demo-copilot')
export class DemoCopilotController {
  constructor(private readonly config: ConfigService) {}

  @Post('lookup')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: LookupDto })
  async lookup(@Body() input: QuestionDto): Promise<LookupDto> {
    if (
      this.config.get('NODE_ENV') !== 'development' ||
      this.config.get('AJERNI_LOCAL_SUPABASE') !== 'true' ||
      getSupabaseOrigin(this.config) !== LOCAL_SUPABASE_ORIGIN
    ) {
      throw new NotFoundException('Source demo unavailable');
    }
    const { lookupSyntheticSource } =
      await import('../../scripts/gp1-ai/legal-copilot-fixture.mjs');
    const result = lookupSyntheticSource(
      demoPassages,
      input.language,
      input.question,
    );
    return { ...result, synthetic: true };
  }
}
