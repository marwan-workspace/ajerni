import {
  Body,
  Controller,
  Get,
  Header,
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
  ApiCreatedResponse,
  ApiHeader,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  IdempotencyKey,
  idempotencyHeader,
} from '../http/idempotency-key.decorator';
import {
  InspectionDetailDto,
  InspectionListQueryDto,
  InspectionPageDto,
  SubmitInspectionDto,
} from './dto/handover-inspection.dto';
import { InspectionsService } from './inspections.service';
import {
  InspectionReviewDto,
  RespondToInspectionDto,
} from './dto/inspection-review.dto';

@ApiTags('Inspections')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('inspections')
export class InspectionsController {
  constructor(private readonly inspections: InspectionsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: InspectionPageDto })
  list(
    @Req() req: AuthenticatedRequest,
    @Query() query: InspectionListQueryDto,
  ) {
    return this.inspections.list(req.user, query);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: InspectionDetailDto })
  find(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.inspections.find(req.user, id);
  }

  @Get(':id/review')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: InspectionReviewDto })
  review(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.inspections.review(req.user, id);
  }

  @Put(':id/review')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: InspectionReviewDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  respond(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: RespondToInspectionDto,
  ) {
    return this.inspections.respond(req.user, id, input);
  }

  @Post()
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: InspectionDetailDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  submit(
    @Req() req: AuthenticatedRequest,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
    @Body() input: SubmitInspectionDto,
  ) {
    return this.inspections.submit(req.user, requestId, input);
  }
}
