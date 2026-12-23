import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiForbiddenResponse,
  ApiNotFoundResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
  ApiTooManyRequestsResponse,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { SimulatedSigningService } from './simulated-signing.service';
import {
  ConfirmSimulatedSignatureDto,
  SimulatedSigningChallengeDto,
  SimulatedSigningStatusDto,
  FrozenVersionDigestDto,
} from './dto/simulated-signing.dto';

@ApiTags('Agreement signing (simulation)')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiNotFoundResponse({ type: ApiErrorResponse })
@ApiConflictResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('contracts/:id/versions/:versionId/signing')
export class SimulatedSigningController {
  constructor(private readonly signing: SimulatedSigningService) {}

  @Post('activate')
  @HttpCode(204)
  @Header('Cache-Control', 'no-store')
  @ApiNoContentResponse()
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  activate(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) contract: string,
    @Param('versionId', ParseUUIDPipe) version: string,
    @Body() input: FrozenVersionDigestDto,
  ) {
    return this.signing.activate(
      req.user,
      contract,
      version,
      input.expectedSha256,
    );
  }

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedSigningStatusDto })
  status(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) contract: string,
    @Param('versionId', ParseUUIDPipe) version: string,
  ) {
    return this.signing.status(req.user, contract, version);
  }

  @Post('challenges')
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: SimulatedSigningChallengeDto })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  @ApiTooManyRequestsResponse({ type: ApiErrorResponse })
  issue(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) contract: string,
    @Param('versionId', ParseUUIDPipe) version: string,
    @Body() input: FrozenVersionDigestDto,
  ) {
    return this.signing.requestCode(
      req.user,
      contract,
      version,
      input.expectedSha256,
    );
  }

  @Post('confirm')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: SimulatedSigningStatusDto })
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  confirm(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) contract: string,
    @Param('versionId', ParseUUIDPipe) version: string,
    @Body() input: ConfirmSimulatedSignatureDto,
  ) {
    return this.signing.confirm(req.user, contract, version, input);
  }
}
