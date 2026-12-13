import {
  Body,
  Controller,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  StreamableFile,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiHeader,
  ApiOkResponse,
  ApiProduces,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import {
  type AuthenticatedRequest,
  SupabaseAuthGuard,
} from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  IdempotencyKey,
  idempotencyHeader,
} from '../http/idempotency-key.decorator';
import {
  AddMaintenancePhotoDto,
  MaintenancePhotoIdDto,
  MaintenancePhotosDto,
} from './maintenance-photos.dto';
import { MaintenancePhotosService } from './maintenance-photos.service';

@ApiTags('Maintenance')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('maintenance/:id/photos')
export class MaintenancePhotosController {
  constructor(private readonly photos: MaintenancePhotosService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: MaintenancePhotosDto })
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

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: MaintenancePhotoIdDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  add(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: AddMaintenancePhotoDto,
  ) {
    return this.photos.add(req.user, id, key, input);
  }
}
