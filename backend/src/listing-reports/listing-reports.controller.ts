import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiForbiddenResponse,
  ApiHeader,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { FalseListingSignalsDto, PhotoReviewQuery } from './false-listing-signals.dto';
import {
  IdempotencyKey,
  idempotencyHeader,
} from '../http/idempotency-key.decorator';
import { UuidPageDto } from '../http/paging.dto';
import {
  ListingModerationAccessDto,
  ListingReportDto,
  ListingReportPageDto,
  ListingReportQueuePageDto,
  ListingReportQueueQueryDto,
  ReviewListingReportDto,
  SubmitListingReportDto,
} from './listing-reports.dto';
import { ListingReportsService } from './listing-reports.service';

@ApiTags('Listing reports')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('listing-reports')
export class ListingReportsController {
  constructor(private readonly reports: ListingReportsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingReportPageDto })
  listMine(@Req() req: AuthenticatedRequest, @Query() input: UuidPageDto) {
    return this.reports.listMine(req.user, input);
  }

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: ListingReportDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  submit(
    @Req() req: AuthenticatedRequest,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: SubmitListingReportDto,
  ) {
    return this.reports.submit(req.user, key, input);
  }
}

@ApiTags('Listing report moderation')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiForbiddenResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('moderation/listing-reports')
export class ListingReportModerationController {
  constructor(private readonly reports: ListingReportsService) {}

  @Get('false-listing-signals')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: FalseListingSignalsDto })
  falseListingSignals(
    @Req() req: AuthenticatedRequest,
    @Query() query: PhotoReviewQuery,
  ) {
    return this.reports.falseListingSignals(req.user, query.include === 'gallery');
  }

  @Get('access')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingModerationAccessDto })
  access(@Req() req: AuthenticatedRequest) {
    return this.reports.access(req.user);
  }

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingReportQueuePageDto })
  queue(
    @Req() req: AuthenticatedRequest,
    @Query() input: ListingReportQueueQueryDto,
  ) {
    return this.reports.queue(req.user, input);
  }

  @Post(':id/decision')
  @HttpCode(204)
  @ApiNoContentResponse()
  @ApiConflictResponse({ type: ApiErrorResponse })
  decide(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: ReviewListingReportDto,
  ) {
    return this.reports.decide(req.user, id, input);
  }
}
