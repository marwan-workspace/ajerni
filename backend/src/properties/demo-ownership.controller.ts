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
import { DemoOwnershipService } from './demo-ownership.service';
import {
  DecideDemoOwnershipDto,
  DemoOwnershipCaseDto,
  DemoOwnershipQueueDto,
  DemoOwnershipStateDto,
  SubmitDemoOwnershipDto,
} from './dto/demo-ownership.dto';

@ApiTags('Local ownership simulation')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('demo-ownership')
export class DemoOwnershipController {
  constructor(private readonly ownership: DemoOwnershipService) {}

  @Get('listings/:id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: DemoOwnershipStateDto })
  status(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.ownership.status(request.user.id, id);
  }

  @Post('listings/:id')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: DemoOwnershipCaseDto })
  submit(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: SubmitDemoOwnershipDto,
  ) {
    return this.ownership.submit(request.user.id, id, input);
  }

  @Get('reviews')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: DemoOwnershipQueueDto })
  queue(@Req() request: AuthenticatedRequest) {
    return this.ownership.queue(request.user.id);
  }

  @Put('reviews/:id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: DemoOwnershipCaseDto })
  decision(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: DecideDemoOwnershipDto,
  ) {
    return this.ownership.decide(request.user.id, id, input);
  }
}
