import {
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import { resolveSimulatedVerificationRuntime } from './simulated-verification-origin';
import { requireLocalSimulation } from '../supabase/local-simulated';
import {
  simulatedAgreementPdfLimit,
  renderSimulatedAgreementPdf,
  type ReservedSimulatedDocument,
} from './render-simulated-agreement-pdf';

const digestPattern = /^[0-9a-f]{64}$/;
const pdfMarker = Buffer.from('%PDF-');

@Injectable()
export class SimulatedDocumentService {
  private rendering = 0;

  constructor(
    private readonly config: ConfigService,
    private readonly supabase: SupabaseService,
  ) {}

  async issue(
    user: AuthenticatedUser,
    contract: string,
    version: string,
    expectedSha256: string,
  ) {
    requireLocalSimulation(this.config, 'signing');
    const client = this.supabase.getAdminClient();
    const binding = {
      p_contract: contract,
      p_version: version,
      p_actor: user.id,
      p_sha256: expectedSha256,
    };
    const { data, error } = await client
      .rpc('reserve_demo_agreement_document', binding)
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    const reserved = data as
      ReservedSimulatedDocument | { id: string; pdfSha256: string };
    if ('pdfSha256' in reserved)
      return { id: reserved.id, sha256: reserved.pdfSha256 };

    if (this.rendering >= 2)
      throw new ServiceUnavailableException('PDF renderer is busy');
    this.rendering++;
    let bytes: Buffer;
    try {
      bytes = await renderSimulatedAgreementPdf(
        reserved,
        resolveSimulatedVerificationRuntime(process.env).baseUrl,
      );
    } catch {
      throw new ServiceUnavailableException('Unable to render the agreement PDF');
    } finally {
      this.rendering--;
    }

    const { data: digest, error: issueError } = await client.rpc(
      'issue_demo_agreement_document',
      {
        ...binding,
        p_document: reserved.id,
        p_pdf_base64: bytes.toString('base64'),
      },
    );
    if (issueError || typeof digest !== 'string' || !digestPattern.test(digest))
      throwDataApiError(issueError);
    return { id: reserved.id, sha256: digest };
  }

  async download(user: AuthenticatedUser, contract: string, version: string) {
    requireLocalSimulation(this.config, 'signing');
    const { data, error } = await this.supabase
      .getAdminClient()
      .rpc('read_demo_agreement_document', {
        p_contract: contract,
        p_version: version,
        p_actor: user.id,
      });
    if (error || typeof data !== 'string' || data.length > 1_420_000)
      throwDataApiError(error);
    const bytes = Buffer.from(data, 'base64');
    if (
      bytes.length > simulatedAgreementPdfLimit ||
      !bytes.subarray(0, 5).equals(pdfMarker)
    )
      throwDataApiError(null);
    return bytes;
  }

  async verificationDigest(document: string) {
    requireLocalSimulation(this.config, 'signing');
    const { data, error } = await this.supabase
      .getAdminClient()
      .rpc('verify_demo_agreement_document', { p_document: document });
    if (error) throwDataApiError(error);
    if (typeof data !== 'string' || !digestPattern.test(data))
      throw new NotFoundException('Issued agreement document not found');
    return data;
  }
}
