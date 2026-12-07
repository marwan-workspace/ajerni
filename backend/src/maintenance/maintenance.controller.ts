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
  AdvanceMaintenance,
  MaintenanceDetail,
  MaintenancePage,
  MaintenanceQuery,
  SubmitMaintenance,
} from './maintenance.dto';
import { MaintenanceService } from './maintenance.service';

@ApiTags('Maintenance')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('maintenance')
export class MaintenanceController {
  constructor(private readonly maintenance: MaintenanceService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: MaintenancePage })
  list(@Req() req: AuthenticatedRequest, @Query() query: MaintenanceQuery) {
    return this.maintenance.list(req.user, query);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: MaintenanceDetail })
  find(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.maintenance.find(req.user, id);
  }

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiCreatedResponse({ type: MaintenanceDetail })
  @ApiConflictResponse({ type: ApiErrorResponse })
  submit(
    @Req() req: AuthenticatedRequest,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: SubmitMaintenance,
  ) {
    return this.maintenance.submit(req.user, key, input);
  }

  @Post(':id/status')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiOkResponse({ type: MaintenanceDetail })
  @ApiConflictResponse({ type: ApiErrorResponse })
  advance(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: AdvanceMaintenance,
  ) {
    return this.maintenance.advance(req.user, id, key, input);
  }
}
