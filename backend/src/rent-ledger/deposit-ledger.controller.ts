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
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiHeader,
  ApiNotFoundResponse,
  ApiOkResponse,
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
  DepositHistoryQueryDto,
  DepositLedgerDto,
  RecordDepositDto,
} from './deposit-ledger.dto';
import { DepositLedgerService } from './deposit-ledger.service';

@ApiTags('Simulated deposit ledger')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiBadRequestResponse({ type: ApiErrorResponse })
@ApiNotFoundResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('deposit-ledger')
export class DepositLedgerController {
  constructor(private readonly ledger: DepositLedgerService) {}

  @Get(':contractId')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: DepositLedgerDto })
  read(
    @Req() req: AuthenticatedRequest,
    @Param('contractId', ParseUUIDPipe) contractId: string,
    @Query() query: DepositHistoryQueryDto,
  ) {
    return this.ledger.read(req.user, contractId, query.before);
  }

  @Post(':contractId/events')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiOkResponse({ type: DepositLedgerDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  record(
    @Req() req: AuthenticatedRequest,
    @Param('contractId', ParseUUIDPipe) contractId: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: RecordDepositDto,
  ) {
    return this.ledger.record(req.user, contractId, key, input);
  }
}
