import {
  Body,
  Controller,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiUnauthorizedResponse,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { ApiErrorResponse } from '../http/api-error.filter';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { SimulatedOwnershipService } from './simulated-ownership.service';
import {
  DecideSimulatedOwnershipDto,
  SimulatedOwnershipCaseDto,
  SimulatedOwnershipQueueDto,
  SimulatedOwnershipStateDto,
  SubmitSimulatedOwnershipDto,
} from './dto/simulated-ownership.dto';

@ApiTags('Local ownership simulation')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('ownership-checks')
export class SimulatedOwnershipController {
  constructor(private readonly ownership: SimulatedOwnershipService) {}

  @Get('listings/:id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedOwnershipStateDto })
  status(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.ownership.status(request.user.id, id);
  }

  @Post('listings/:id')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: SimulatedOwnershipCaseDto })
  submit(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: SubmitSimulatedOwnershipDto,
  ) {
    return this.ownership.submit(request.user.id, id, input);
  }

  @Get('reviews')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedOwnershipQueueDto })
  queue(@Req() request: AuthenticatedRequest) {
    return this.ownership.queue(request.user.id);
  }

  @Put('reviews/:id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedOwnershipCaseDto })
  decision(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: DecideSimulatedOwnershipDto,
  ) {
    return this.ownership.decide(request.user.id, id, input);
  }
}
