import {
  Body,
  Controller,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  Res,
  StreamableFile,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiUnauthorizedResponse,
  ApiCreatedResponse,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiProduces,
  ApiTags,
} from '@nestjs/swagger';
import type { FastifyReply } from 'fastify';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { SimulatedDocumentService } from './simulated-document.service';
import {
  simulatedVerifierCsp,
  renderSimulatedDocumentVerifier,
} from './simulated-document-verifier';
import {
  SimulatedDocumentDto,
  FrozenVersionDigestDto,
} from './dto/simulated-signing.dto';

@ApiTags('Agreement signing (simulation)')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiNotFoundResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('contracts/:id/versions/:versionId/document')
export class SimulatedDocumentController {
  constructor(private readonly documents: SimulatedDocumentService) {}

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: SimulatedDocumentDto })
  issue(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) contract: string,
    @Param('versionId', ParseUUIDPipe) version: string,
    @Body() body: FrozenVersionDigestDto,
  ) {
    return this.documents.issue(
      req.user,
      contract,
      version,
      body.expectedSha256,
    );
  }

  @Get('content')
  @Header('Cache-Control', 'no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  @ApiProduces('application/pdf')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  async read(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) contract: string,
    @Param('versionId', ParseUUIDPipe) version: string,
  ) {
    return new StreamableFile(
      await this.documents.download(req.user, contract, version),
      {
        type: 'application/pdf',
        disposition: 'attachment; filename="ajerni-agreement.pdf"',
      },
    );
  }
}

@ApiTags('Agreement signing (simulation)')
@Controller('agreement-verification')
export class SimulatedDocumentVerificationController {
  constructor(private readonly documents: SimulatedDocumentService) {}

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @Header('Content-Security-Policy', simulatedVerifierCsp)
  @Header('X-Content-Type-Options', 'nosniff')
  @Header('Referrer-Policy', 'no-referrer')
  @ApiProduces('text/html')
  @ApiOkResponse({ schema: { type: 'string' } })
  async verify(
    @Param('id', ParseUUIDPipe) id: string,
    @Res({ passthrough: true }) reply: FastifyReply,
  ) {
    const digest = await this.documents.verificationDigest(id);
    reply.type('text/html; charset=utf-8');
    return renderSimulatedDocumentVerifier(digest);
  }
}
