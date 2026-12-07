import {
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { UuidPageDto } from '../http/paging.dto';
import { PropertyPage } from './dto/public-property.dto';
import { PropertiesService } from './properties.service';

@ApiTags('Favorites')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('favorites')
export class PropertyFavoritesController {
  constructor(private readonly properties: PropertiesService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: PropertyPage })
  list(@Req() req: AuthenticatedRequest, @Query() query: UuidPageDto) {
    return this.properties.listFavorites(req.user, query);
  }

  @Put(':id')
  @HttpCode(204)
  @ApiNoContentResponse()
  save(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.setFavorite(req.user, id, true);
  }

  @Delete(':id')
  @HttpCode(204)
  @ApiNoContentResponse()
  remove(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.setFavorite(req.user, id, false);
  }
}
