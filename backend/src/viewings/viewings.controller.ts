import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Param,
  ParseEnumPipe,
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
  ApiOkResponse,
  ApiParam,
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
import { UuidPageDto } from '../http/paging.dto';
import {
  RequestViewingDto,
  ViewingDto,
  ViewingPageDto,
  viewingActions,
} from './viewings.dto';
import type { ViewingAction } from './viewings.dto';
import { ViewingsService } from './viewings.service';

@ApiTags('Viewings')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('viewings')
export class ViewingsController {
  constructor(private readonly viewings: ViewingsService) {}

  @Get('conversation/:id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ViewingPageDto })
  list(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: UuidPageDto,
  ) {
    return this.viewings.list(req.user, id, query);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ViewingDto })
  find(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.viewings.find(req.user, id);
  }

  @Post()
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: ViewingDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  request(
    @Req() req: AuthenticatedRequest,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: RequestViewingDto,
  ) {
    return this.viewings.request(req.user, key, input);
  }

  @Post(':id/:action')
  @HttpCode(200)
  @ApiParam({ name: 'action', enum: Object.values(viewingActions) })
  @ApiOkResponse({ type: ViewingDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  decide(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('action', new ParseEnumPipe(viewingActions)) action: ViewingAction,
  ) {
    return this.viewings.decide(req.user, id, action);
  }
}
