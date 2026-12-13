import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Put,
  Req,
  StreamableFile,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiProduces,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  ListingGalleryDto,
  ListingPhotoCaptionDto,
  ListingPhotoDto,
  ListingPhotoOrderDto,
} from './dto/listing-gallery.dto';
import { ListingGalleryService } from './listing-gallery.service';

@ApiTags('Listing photos')
@Controller('properties/:propertyId/photos')
export class PublicListingGalleryController {
  constructor(private readonly gallery: ListingGalleryService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingGalleryDto })
  list(@Param('propertyId', ParseUUIDPipe) id: string) {
    return this.gallery.list(id);
  }

  @Get(':photoId/content')
  @Header('Cache-Control', 'no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  @ApiProduces('image/webp')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async photo(
    @Param('propertyId', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
  ) {
    return new StreamableFile(await this.gallery.read(id, photoId), {
      type: 'image/webp',
    });
  }
}

@ApiTags('Listing photos')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('properties/mine/:propertyId/photos')
export class OwnerListingGalleryController {
  constructor(private readonly gallery: ListingGalleryService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingGalleryDto })
  list(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) id: string,
  ) {
    return this.gallery.list(id, req.user);
  }

  @Get(':photoId/content')
  @Header('Cache-Control', 'no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  @ApiProduces('image/webp')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async photo(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
  ) {
    return new StreamableFile(await this.gallery.read(id, photoId, req.user), {
      type: 'image/webp',
    });
  }

  @Put(':uploadId/finalize')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ListingPhotoDto })
  finalize(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) id: string,
    @Param('uploadId', ParseUUIDPipe) uploadId: string,
  ) {
    return this.gallery.finish(req.user, id, uploadId);
  }

  @Put(':photoId/caption')
  @HttpCode(204)
  @ApiNoContentResponse()
  caption(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
    @Body() body: ListingPhotoCaptionDto,
  ) {
    return this.gallery.setCaption(req.user, id, photoId, body.caption);
  }

  @Put('order')
  @HttpCode(204)
  @ApiNoContentResponse()
  order(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) id: string,
    @Body() body: ListingPhotoOrderDto,
  ) {
    return this.gallery.order(req.user, id, body.ids);
  }

  @Delete(':photoId')
  @HttpCode(204)
  @ApiNoContentResponse()
  delete(
    @Req() req: AuthenticatedRequest,
    @Param('propertyId', ParseUUIDPipe) id: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
  ) {
    return this.gallery.remove(req.user, id, photoId);
  }
}
