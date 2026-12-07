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
  EvidenceUploadReceiptDto,
  ReserveEvidenceUploadDto,
} from './dto/evidence-upload.dto';
import { InspectionEvidenceService } from './inspection-evidence.service';

@ApiTags('Inspections')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('inspections/:id/evidence-uploads')
export class InspectionEvidenceController {
  constructor(private readonly evidence: InspectionEvidenceService) {}

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: EvidenceUploadReceiptDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  reserve(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
    @Body() input: ReserveEvidenceUploadDto,
  ) {
    return this.evidence.reserve(req.user, id, requestId, input);
  }

  @Get(':uploadId')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: EvidenceUploadReceiptDto })
  getReceipt(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('uploadId', ParseUUIDPipe) uploadId: string,
  ) {
    return this.evidence.getReceipt(req.user, id, uploadId);
  }
}
