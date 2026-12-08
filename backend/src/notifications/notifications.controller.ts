import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  NotificationAcknowledgementDto,
  NotificationPageDto,
  NotificationPreferencesDto,
  NotificationsQueryDto,
} from './notifications.dto';
import { NotificationsService } from './notifications.service';

@ApiTags('Notifications')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: NotificationPageDto })
  list(
    @Req() req: AuthenticatedRequest,
    @Query() query: NotificationsQueryDto,
  ) {
    return this.notifications.list(req.user, query);
  }

  @Get('preferences')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: NotificationPreferencesDto })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  preferences(@Req() req: AuthenticatedRequest) {
    return this.notifications.preferences(req.user);
  }

  @Put('preferences')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: NotificationPreferencesDto })
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  savePreferences(
    @Req() req: AuthenticatedRequest,
    @Body() body: NotificationPreferencesDto,
  ) {
    return this.notifications.savePreferences(req.user, body);
  }

  @Post(':id/read')
  @HttpCode(200)
  @ApiOkResponse({ type: NotificationAcknowledgementDto })
  markRead(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.notifications.markRead(req.user, id);
  }
}
