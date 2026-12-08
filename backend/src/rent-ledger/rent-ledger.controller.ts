import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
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
  ApiHeader,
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
  CreateRentCharge,
  RentCharge,
  RentLedgerPage,
  RentLedgerQuery,
} from './rent-ledger.dto';
import { RentLedgerService } from './rent-ledger.service';

@ApiTags('Simulated rent ledger')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('rent-ledger')
export class RentLedgerController {
  constructor(private readonly ledger: RentLedgerService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: RentLedgerPage })
  list(@Req() req: AuthenticatedRequest, @Query() query: RentLedgerQuery) {
    return this.ledger.list(req.user, query);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: RentCharge })
  find(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.ledger.find(req.user, id);
  }

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: RentCharge })
  @ApiConflictResponse({ type: ApiErrorResponse })
  create(
    @Req() req: AuthenticatedRequest,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: CreateRentCharge,
  ) {
    return this.ledger.create(req.user, key, input);
  }

  @Post(':id/simulate-payment')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiOkResponse({ type: RentCharge })
  @ApiConflictResponse({ type: ApiErrorResponse })
  simulate(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
  ) {
    return this.ledger.record(req.user, id, key, 'payment_simulated');
  }

  @Post(':id/simulate-cliq')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiOkResponse({ type: RentCharge })
  @ApiConflictResponse({ type: ApiErrorResponse })
  simulateCliq(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
  ) {
    return this.ledger.record(req.user, id, key, 'cliq_demo');
  }

  @Post(':id/reconcile')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiOkResponse({ type: RentCharge })
  @ApiConflictResponse({ type: ApiErrorResponse })
  reconcile(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
  ) {
    return this.ledger.record(req.user, id, key, 'reconciled');
  }
}
