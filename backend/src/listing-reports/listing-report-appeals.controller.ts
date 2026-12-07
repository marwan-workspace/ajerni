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
  ApiConflictResponse,
  ApiForbiddenResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  DecideListingReportAppealDto,
  ListingReportAppealDto,
  ListingReportAppealQueuePageDto,
  ListingReportAppealQueueQueryDto,
  SubmitListingReportAppealDto,
} from './listing-report-appeals.dto';
import { ListingReportAppealsService } from './listing-report-appeals.service';

@ApiTags('Listing reports')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('listing-reports/:reportId/appeal')
export class ListingReportAppealsController {
  constructor(private readonly appeals: ListingReportAppealsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingReportAppealDto })
  findMine(
    @Req() req: AuthenticatedRequest,
    @Param('reportId', ParseUUIDPipe) reportId: string,
  ) {
    return this.appeals.findMine(req.user, reportId);
  }

  @Put()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingReportAppealDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  submit(
    @Req() req: AuthenticatedRequest,
    @Param('reportId', ParseUUIDPipe) reportId: string,
    @Body() input: SubmitListingReportAppealDto,
  ) {
    return this.appeals.submit(req.user, reportId, input.grounds);
  }
}

@ApiTags('Listing report moderation')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiForbiddenResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('moderation/listing-report-appeals')
export class ListingReportAppealModerationController {
  constructor(private readonly appeals: ListingReportAppealsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingReportAppealQueuePageDto })
  queue(
    @Req() req: AuthenticatedRequest,
    @Query() input: ListingReportAppealQueueQueryDto,
  ) {
    return this.appeals.queue(req.user, input);
  }

  @Post(':reportId/decision')
  @HttpCode(204)
  @ApiNoContentResponse()
  @ApiConflictResponse({ type: ApiErrorResponse })
  decide(
    @Req() req: AuthenticatedRequest,
    @Param('reportId', ParseUUIDPipe) reportId: string,
    @Body() input: DecideListingReportAppealDto,
  ) {
    return this.appeals.decide(req.user, reportId, input);
  }
}
