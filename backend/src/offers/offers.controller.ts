import {
  Body,
  Controller,
  createParamDecorator,
  ExecutionContext,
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
  CounterOfferDto,
  CreateOfferDto,
  DecideOfferDto,
  ListOffersQueryDto,
  OfferCommandDto,
  OfferDetailDto,
  OfferPageDto,
} from './dto/offer.dto';
import { OffersService } from './offers.service';

const idempotencyHeader = {
  name: 'Idempotency-Key',
  required: true,
  description: 'Caller-generated UUID reused only for the same command',
};
const IdempotencyKey = createParamDecorator(
  (_: unknown, context: ExecutionContext) =>
    context.switchToHttp().getRequest<AuthenticatedRequest>().headers[
      'idempotency-key'
    ],
);
const decisions = {
  accept: 'accept',
  reject: 'reject',
  withdraw: 'withdraw',
} as const;

@ApiTags('Offers')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiForbiddenResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('offers')
export class OffersController {
  constructor(private readonly offers: OffersService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: OfferPageDto })
  list(@Req() req: AuthenticatedRequest, @Query() query: ListOffersQueryDto) {
    return this.offers.list(req.user, query);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: OfferDetailDto })
  find(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.offers.find(req.user, id);
  }

  @Post()
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: OfferCommandDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  create(
    @Req() req: AuthenticatedRequest,
    @Body() body: CreateOfferDto,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
  ) {
    return this.offers.command(req.user, requestId, {
      action: 'create',
      propertyId: body.propertyId,
      terms: body,
    });
  }

  @Post(':id/counter')
  @HttpCode(200)
  @ApiHeader(idempotencyHeader)
  @ApiOkResponse({ type: OfferCommandDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  counter(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CounterOfferDto,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
  ) {
    return this.offers.command(req.user, requestId, {
      action: 'counter',
      offerId: id,
      revision: body.expectedRevision,
      terms: body,
    });
  }

  @Post(':id/:action')
  @HttpCode(200)
  @ApiHeader(idempotencyHeader)
  @ApiParam({ name: 'action', enum: Object.values(decisions) })
  @ApiOkResponse({ type: OfferCommandDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  decide(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('action', new ParseEnumPipe(decisions))
    action: keyof typeof decisions,
    @Body() body: DecideOfferDto,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
  ) {
    return this.offers.command(req.user, requestId, {
      action,
      offerId: id,
      revision: body.expectedRevision,
    });
  }
}
