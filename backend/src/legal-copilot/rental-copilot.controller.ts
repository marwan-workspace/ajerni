import {
  Body,
  Controller,
  Header,
  HttpCode,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { IsIn, IsString, Length, Matches } from 'class-validator';
import {
  SupabaseAuthGuard,
  type AuthenticatedRequest,
} from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { requireLocalSimulation } from '../supabase/local-simulated';
import { SupabaseService } from '../supabase/supabase.service';
import { matchTopic, needsRentalContext } from './rental-scope';
import { citation, passages, type Language } from './rental-sources';
import { rank } from './source-ranking';

class RentalQuestion {
  @ApiProperty({ enum: ['en', 'ar'] })
  @IsIn(['en', 'ar'])
  language!: Language;
  @ApiProperty({ minLength: 1, maxLength: 240 })
  @IsString()
  @Length(1, 240)
  @Matches(/\S/)
  question!: string;
}
class RentalCitation {
  @ApiProperty() summary!: string;
  @ApiProperty() reference!: string;
  @ApiProperty() url!: string;
}
class RentalAnswer {
  @ApiProperty({ enum: ['matched', 'unsupported'] })
  status!: 'matched' | 'unsupported';
  @ApiProperty({ enum: ['local', 'gemini-ranked'] })
  mode!: 'local' | 'gemini-ranked';
  @ApiProperty({ type: [RentalCitation] })
  sources!: RentalCitation[];
  @ApiProperty() notice!: string;
  @ApiPropertyOptional({
    description:
      'Present on an unsupported answer when the topic is covered but the question does not mention a rental.',
  })
  needsContext?: boolean;
}
@ApiTags('Jordan rental information pilot')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('legal-copilot')
export class RentalCopilotController {
  // The prompt holds only a fixed topic and focus, so a valid choice suits every
  // reader. At most one entry per pair. "none" and failures are asked again.
  private readonly rankings = new Map<string, string>();

  constructor(
    private readonly config: ConfigService,
    private readonly supabase: SupabaseService,
  ) {}

  @Post('ask')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: RentalAnswer })
  async ask(
    @Req() req: AuthenticatedRequest,
    @Body() input: RentalQuestion,
  ): Promise<RentalAnswer> {
    requireLocalSimulation(this.config, 'handbook');
    const notice =
      input.language === 'ar'
        ? 'معلومات عامة من المصادر المذكورة فقط. قد تنطبق تعديلات أو قوانين خاصة. استشر محامياً أردنياً بشأن حالتك.'
        : 'General information from the cited documents only. Amendments or special laws may apply. Consult a Jordanian lawyer for advice on your situation.';
    const unsupported = {
      status: 'unsupported',
      mode: 'local',
      sources: [],
      notice,
    } satisfies RentalAnswer;
    const match = matchTopic(input.question);
    if (!match)
      return needsRentalContext(input.question)
        ? { ...unsupported, needsContext: true }
        : unsupported;
    const selected = passages(match.topic);
    const key = this.config.get<string>('GEMINI_API_KEY')?.trim();
    const prompt = `${match.topic}|${match.focus}`;
    let first = key ? this.rankings.get(prompt) : undefined;
    if (key && !first) {
      try {
        const { data, error } = await this.supabase
          .getAdminClient()
          .rpc('ajerni_reserve_copilot_call', { p_actor: req.user.id });
        if (!error && data === true) first = await rank(key, match);
      } catch {
        // No provider retry or exception payload. Keep the verified local references.
      }
    }
    if (first === 'none') return { ...unsupported, mode: 'gemini-ranked' };
    const best = selected.find((item) => item.id === first);
    if (best) this.rankings.set(prompt, best.id);
    // A model can only reorder the locally eligible sources. Never omit a qualification.
    const ordered = best
      ? [best, ...selected.filter((item) => item !== best)]
      : selected;
    return {
      status: 'matched',
      mode: best ? 'gemini-ranked' : 'local',
      notice,
      sources: ordered.map((p) => citation(p, input.language)),
    };
  }
}
