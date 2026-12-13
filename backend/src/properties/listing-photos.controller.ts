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
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiHeader,
  ApiNotFoundResponse,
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
  ListingPhotoReceiptDto,
  ReserveListingPhotoDto,
} from './dto/listing-photo-upload.dto';
import { ListingPhotosService } from './listing-photos.service';

@ApiTags('Properties')
@ApiBearerAuth()
@ApiBadRequestResponse({ type: ApiErrorResponse })
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiNotFoundResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('properties/mine/:propertyId/photo-uploads')
export class ListingPhotosController {
  constructor(private readonly photos: ListingPhotosService) {}

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: ListingPhotoReceiptDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  reserve(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) propertyId: string,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
    @Body() input: ReserveListingPhotoDto,
  ) {
    return this.photos.reserve(req.user, propertyId, requestId, input);
  }

  @Get(':uploadId')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingPhotoReceiptDto })
  getReceipt(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) propertyId: string,
    @Param('uploadId', ParseUUIDPipe) uploadId: string,
  ) {
    return this.photos.getReceipt(req.user, propertyId, uploadId);
  }
}
