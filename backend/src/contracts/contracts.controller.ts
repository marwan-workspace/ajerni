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
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { UuidPageDto } from '../http/paging.dto';
import { ContractsService } from './contracts.service';
import {
  ContractDetailDto,
  ContractPageDto,
  DraftFromOfferDto,
} from './dto/contract-draft.dto';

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

  @Post('from-offer')
  @ApiCreatedResponse({ type: ContractDetailDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  draft(@Req() req: AuthenticatedRequest, @Body() input: DraftFromOfferDto) {
    return this.contracts.draft(req.user, input.offerId);
  }
}
