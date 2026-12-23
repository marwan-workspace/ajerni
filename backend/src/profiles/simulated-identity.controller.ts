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
import { SimulatedIdentityService } from './simulated-identity.service';
import {
  DecideSimulatedIdentityDto,
  SimulatedIdentityCaseDto,
  SimulatedIdentityQueueDto,
  SimulatedIdentityStateDto,
  SubmitSimulatedIdentityDto,
} from './dto/simulated-identity.dto';

@ApiTags('Local identity simulation')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('identity-checks')
export class SimulatedIdentityController {
  constructor(private readonly identity: SimulatedIdentityService) {}

  @Get('me')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedIdentityStateDto })
  status(@Req() request: AuthenticatedRequest) {
    return this.identity.status(request.user.id);
  }

  @Post('me')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: SimulatedIdentityCaseDto })
  submit(
    @Req() request: AuthenticatedRequest,
    @Body() input: SubmitSimulatedIdentityDto,
  ) {
    return this.identity.submit(request.user.id, input);
  }

  @Get('reviews')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedIdentityQueueDto })
  queue(@Req() request: AuthenticatedRequest) {
    return this.identity.queue(request.user.id);
  }

  @Put('reviews/:id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedIdentityCaseDto })
  decision(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: DecideSimulatedIdentityDto,
  ) {
    return this.identity.decision(request.user.id, id, input);
  }
}
