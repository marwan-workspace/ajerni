import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiUnauthorizedResponse,
  ApiCreatedResponse,
  ApiHeader,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { ApiErrorResponse } from '../http/api-error.filter';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import {
  IdempotencyKey,
  idempotencyHeader,
} from '../http/idempotency-key.decorator';
import {
  ConversationReportAccess,
  ConversationReportPage,
  ConversationReportQuery,
  ConversationReportReceipt,
  DecideConversationReportDto,
  SubmitConversationReportDto,
} from './conversation-reports.dto';
import { ConversationReportsService } from './conversation-reports.service';

@ApiTags('Conversation reports')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('conversation-reports')
export class ConversationReportsController {
  constructor(private readonly reports: ConversationReportsService) {}

  @Post()
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: ConversationReportReceipt })
  submit(
    @Req() req: AuthenticatedRequest,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: SubmitConversationReportDto,
  ) {
    return this.reports.submit(req.user, key, input);
  }

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ConversationReportPage })
  list(
    @Req() req: AuthenticatedRequest,
    @Query() query: ConversationReportQuery,
  ) {
    return this.reports.list(req.user, query, false);
  }

  @Get('review-access')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ConversationReportAccess })
  access(@Req() req: AuthenticatedRequest) {
    return this.reports.access(req.user);
  }

  @Get('queue')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ConversationReportPage })
  queue(
    @Req() req: AuthenticatedRequest,
    @Query() query: ConversationReportQuery,
  ) {
    return this.reports.list(req.user, query, true);
  }

  @Put('queue/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  decide(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: DecideConversationReportDto,
  ) {
    return this.reports.decide(req.user, id, input);
  }
}
