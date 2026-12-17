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
import { DemoDocumentService } from './demo-document.service';
import {
  demoVerifierCsp,
  renderDemoDocumentVerifier,
} from './demo-document-verifier';
import {
  DemoDocumentDto,
  FrozenVersionDigestDto,
} from './dto/demo-signing.dto';

@ApiTags('Local Demo Signing')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@ApiNotFoundResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('contracts/:id/versions/:versionId/demo-document')
export class DemoDocumentController {
  constructor(private readonly documents: DemoDocumentService) {}

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiCreatedResponse({ type: DemoDocumentDto })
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
        disposition: 'attachment; filename="ajerni-demo-agreement.pdf"',
      },
    );
  }
}

@ApiTags('Local Demo Signing')
@Controller('demo-agreement-verification')
export class DemoDocumentVerificationController {
  constructor(private readonly documents: DemoDocumentService) {}

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @Header('Content-Security-Policy', demoVerifierCsp)
  @Header('X-Content-Type-Options', 'nosniff')
  @Header('Referrer-Policy', 'no-referrer')
  @ApiProduces('text/html')
  @ApiOkResponse({ schema: { type: 'string' } })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  async verify(
    @Param('id', ParseUUIDPipe) id: string,
    @Res({ passthrough: true }) reply: FastifyReply,
  ) {
    const digest = await this.documents.verificationDigest(id);
    reply.type('text/html; charset=utf-8');
    return renderDemoDocumentVerifier(digest);
  }
}
