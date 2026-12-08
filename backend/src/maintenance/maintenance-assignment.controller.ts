import {
  Body,
  Controller,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiConflictResponse,
  ApiHeader,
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
  AssignmentHistoryDto,
  MaintenanceAssignmentDto,
  SetMaintenanceAssignmentDto,
} from './maintenance-assignment.dto';
import { MaintenanceAssignmentService } from './maintenance-assignment.service';

@ApiTags('Maintenance')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('maintenance/:id/assignment')
export class MaintenanceAssignmentController {
  constructor(private readonly assignment: MaintenanceAssignmentService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: MaintenanceAssignmentDto })
  read(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: AssignmentHistoryDto,
  ) {
    return this.assignment.read(req.user, id, query.before);
  }

  @Put()
  @Header('Cache-Control', 'no-store')
  @ApiHeader(idempotencyHeader)
  @ApiOkResponse({ type: MaintenanceAssignmentDto })
  @ApiConflictResponse({ type: ApiErrorResponse })
  assign(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @IdempotencyKey(ParseUUIDPipe) key: string,
    @Body() input: SetMaintenanceAssignmentDto,
  ) {
    return this.assignment.assign(req.user, id, key, input);
  }
}
