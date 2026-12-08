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
  ApiHeader,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { UuidPageDto } from '../http/paging.dto';
import {
  IdempotencyKey,
  idempotencyHeader,
} from '../http/idempotency-key.decorator';
import { ContractsService } from './contracts.service';
import {
  ContractDetailDto,
  ContractPageDto,
  ContractVersionDto,
  DraftFromOfferDto,
} from './dto/contract-draft.dto';

import { ProposeContractVersionDto } from './dto/propose-contract-version.dto';

@ApiTags('Contracts')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('contracts')
export class ContractsController {
  constructor(private readonly contracts: ContractsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ContractPageDto })
  list(@Req() req: AuthenticatedRequest, @Query() query: UuidPageDto) {
    return this.contracts.list(req.user, query);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ContractDetailDto })
  find(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.contracts.find(req.user, id);
  }

  @Post(':id/versions')
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: ContractVersionDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  proposeVersion(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
    @Body() input: ProposeContractVersionDto,
  ) {
    return this.contracts.proposeVersion(req.user, id, requestId, input);
  }

  @Post('from-offer')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: ContractDetailDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  draft(@Req() req: AuthenticatedRequest, @Body() input: DraftFromOfferDto) {
    return this.contracts.draft(req.user, input.offerId);
  }
}
