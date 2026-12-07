import {
  Body,
  Controller,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { ContractReviewsService } from './contract-reviews.service';
import {
  RecordVersionReviewDto,
  VersionReviewDto,
  VersionReviewsDto,
} from './dto/version-review.dto';

@ApiTags('Contracts')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('contracts/:id/versions/:versionId/reviews')
export class ContractReviewsController {
  constructor(private readonly reviews: ContractReviewsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: VersionReviewsDto })
  list(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('versionId', ParseUUIDPipe) versionId: string,
  ) {
    return this.reviews.list(req.user, id, versionId);
  }

  @Post()
  @ApiCreatedResponse({ type: VersionReviewDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  record(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('versionId', ParseUUIDPipe) versionId: string,
    @Body() input: RecordVersionReviewDto,
  ) {
    return this.reviews.record(req.user, id, versionId, input);
  }
}
