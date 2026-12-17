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
import { DemoIdentityService } from './demo-identity.service';
import {
  DecideDemoIdentityDto,
  DemoIdentityCaseDto,
  DemoIdentityQueueDto,
  DemoIdentityStateDto,
  SubmitDemoIdentityDto,
} from './dto/demo-identity.dto';

@ApiTags('Local identity simulation')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('demo-identity')
export class DemoIdentityController {
  constructor(private readonly identity: DemoIdentityService) {}

  @Get('me')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: DemoIdentityStateDto })
  status(@Req() request: AuthenticatedRequest) {
    return this.identity.status(request.user.id);
  }

  @Post('me')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: DemoIdentityCaseDto })
  submit(
    @Req() request: AuthenticatedRequest,
    @Body() input: SubmitDemoIdentityDto,
  ) {
    return this.identity.submit(request.user.id, input);
  }

  @Get('reviews')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: DemoIdentityQueueDto })
  queue(@Req() request: AuthenticatedRequest) {
    return this.identity.queue(request.user.id);
  }

  @Put('reviews/:id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: DemoIdentityCaseDto })
  decision(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: DecideDemoIdentityDto,
  ) {
    return this.identity.decision(request.user.id, id, input);
  }
}
