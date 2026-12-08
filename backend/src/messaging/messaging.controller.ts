import {
  Body,
  Controller,
  Get,
  Header,
  Param,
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
  ApiTags,
  ApiTooManyRequestsResponse,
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
  ConversationDto,
  ConversationPageDto,
  MessageDto,
  MessagePageDto,
  MessagesQueryDto,
  OpenConversationDto,
  SendMessageDto,
} from './messaging.dto';
import { MessagingService } from './messaging.service';

@ApiTags('Conversations')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('conversations')
export class MessagingController {
  constructor(private readonly messaging: MessagingService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ConversationPageDto })
  list(@Req() req: AuthenticatedRequest, @Query() query: UuidPageDto) {
    return this.messaging.list(req.user, query);
  }

  @Post()
  @ApiCreatedResponse({ type: ConversationDto })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  open(@Req() req: AuthenticatedRequest, @Body() body: OpenConversationDto) {
    return this.messaging.open(req.user, body.propertyId);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ConversationDto })
  find(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.messaging.find(req.user, id);
  }

  @Get(':id/messages')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: MessagePageDto })
  listMessages(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: MessagesQueryDto,
  ) {
    return this.messaging.listMessages(req.user, id, query);
  }

  @Post(':id/messages')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: MessageDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  @ApiTooManyRequestsResponse({ type: ApiErrorResponse })
  send(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: SendMessageDto,
  ) {
    return this.messaging.send(req.user, id, key, input.body);
  }
}
