import {
  Controller,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Put,
  Req,
  StreamableFile,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiUnauthorizedResponse,
  ApiOkResponse,
  ApiProduces,
  ApiTags,
} from '@nestjs/swagger';
import { ApiErrorResponse } from '../http/api-error.filter';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { EvidenceUploadReceiptDto } from './dto/evidence-upload.dto';
import { InspectionPhotosDto } from './dto/inspection-photo.dto';
import { InspectionPhotosService } from './inspection-photos.service';

@ApiTags('Inspections')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('inspections/:id/photos')
export class InspectionPhotosController {
  constructor(private readonly photos: InspectionPhotosService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: InspectionPhotosDto })
  list(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.photos.list(req.user, id);
  }

  @Get(':photoId/content')
  @Header('Cache-Control', 'no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  @ApiProduces('image/webp')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async read(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
  ) {
    return new StreamableFile(await this.photos.read(req.user, id, photoId), {
      type: 'image/webp',
    });
  }

  @Put(':photoId/finalize')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: EvidenceUploadReceiptDto })
  finish(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
  ) {
    return this.photos.finish(req.user, id, photoId);
  }
}
