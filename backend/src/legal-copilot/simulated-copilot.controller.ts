import {
  Body,
  Controller,
  Header,
  HttpCode,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  ApiBearerAuth,
  ApiUnauthorizedResponse,
  ApiOkResponse,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { ApiErrorResponse } from '../http/api-error.filter';
import { IsIn, IsString, Length, Matches } from 'class-validator';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import { requireLocalSimulation } from '../supabase/local-simulated';
import { simulatedPassages } from './simulated-handbook';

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
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('sample-copilot')
export class SimulatedCopilotController {
  constructor(private readonly config: ConfigService) {}

  @Post('lookup')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: LookupDto })
  async lookup(@Body() input: QuestionDto): Promise<LookupDto> {
    requireLocalSimulation(this.config, 'handbook');
    const { lookupSyntheticSource } =
      await import('../../scripts/gp1-ai/legal-copilot-fixture.mjs');
    const result = lookupSyntheticSource(
      simulatedPassages,
      input.language,
      input.question,
    );
    return { ...result, synthetic: true };
  }
}
