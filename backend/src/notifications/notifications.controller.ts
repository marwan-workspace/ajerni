import {
  Body,
  Controller,
  Delete,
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
  ApiConflictResponse,
  ApiNotFoundResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  InboxDeviceDto,
  NotificationAcknowledgementDto,
  NotificationPageDto,
  NotificationPreferencesDto,
  SaveNotificationPreferencesDto,
  NotificationsQueryDto,
  ReadNotificationsDto,
} from './notifications.dto';
import { NotificationsService } from './notifications.service';

@ApiTags('Notifications')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Put('devices/:installationId')
  @HttpCode(204)
  @Header('Cache-Control', 'no-store')
  @ApiNoContentResponse()
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  @ApiConflictResponse({ type: ApiErrorResponse })
  registerDevice(
    @Req() req: AuthenticatedRequest,
    @Param('installationId', ParseUUIDPipe) id: string,
    @Body() body: InboxDeviceDto,
  ) {
    return this.notifications.registerDevice(req.user, id, body);
  }

  @Delete('devices/:installationId')
  @HttpCode(204)
  @Header('Cache-Control', 'no-store')
  @ApiNoContentResponse()
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  removeDevice(
    @Req() req: AuthenticatedRequest,
    @Param('installationId', ParseUUIDPipe) id: string,
  ) {
    return this.notifications.removeDevice(req.user, id);
  }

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
    @Body() body: SaveNotificationPreferencesDto,
  ) {
    return this.notifications.savePreferences(req.user, body);
  }

  @Post('read-all')
  @HttpCode(204)
  @ApiNoContentResponse()
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  markAllRead(
    @Req() req: AuthenticatedRequest,
    @Body() body: ReadNotificationsDto,
  ) {
    return this.notifications.markAllRead(req.user, body.throughId);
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
