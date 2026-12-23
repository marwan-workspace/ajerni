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
  ApiBearerAuth,
  ApiConflictResponse,
  ApiHeader,
  ApiCreatedResponse,
  ApiNoContentResponse,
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
import { SimulatedSigningService } from './simulated-signing.service';
import { PropertyHistoryDto } from './dto/property-history.dto';
import {
  ContractDetailDto,
  ContractPageDto,
  ContractVersionDto,
  DraftFromOfferDto,
} from './dto/contract-draft.dto';

import { ProposeContractVersionDto } from './dto/propose-contract-version.dto';
import {
  LeaseRenewalReceiptDto,
  LeaseRenewalStateDto,
  ProposeLeaseRenewalDto,
  RespondToLeaseRenewalDto,
} from './dto/lease-renewal.dto';

@ApiTags('Contracts')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('contracts')
export class ContractsController {
  constructor(
    private readonly contracts: ContractsService,
    private readonly signing: SimulatedSigningService,
  ) {}

  @Post(':id/renewal/:proposal/renewal-draft')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: LeaseRenewalReceiptDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  prepareRenewal(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) contract: string,
    @Param('proposal', ParseUUIDPipe) proposal: string,
  ) {
    return this.signing.prepareRenewal(req.user, contract, proposal);
  }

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

  @Get(':id/property-history')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: PropertyHistoryDto })
  propertyHistory(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.contracts.propertyHistory(req.user, id);
  }

  @Get(':id/renewal')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: LeaseRenewalStateDto })
  renewal(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.contracts.renewal(req.user, id);
  }

  @Post(':id/renewal')
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: LeaseRenewalReceiptDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  proposeRenewal(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) requestId: string,
    @Body() input: ProposeLeaseRenewalDto,
  ) {
    return this.contracts.proposeRenewal(req.user, id, requestId, input);
  }

  @Put(':id/renewal/:proposal')
  @HttpCode(204)
  @Header('Cache-Control', 'no-store')
  @ApiNoContentResponse()
  @ApiConflictResponse({ type: ApiErrorResponse })
  respondToRenewal(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('proposal', ParseUUIDPipe) proposal: string,
    @Body() input: RespondToLeaseRenewalDto,
  ) {
    return this.contracts.respondToRenewal(
      req.user,
      id,
      proposal,
      input.decision,
    );
  }

  @Post('from-offer')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: ContractDetailDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  draft(@Req() req: AuthenticatedRequest, @Body() input: DraftFromOfferDto) {
    return this.contracts.draft(req.user, input.offerId);
  }
}
