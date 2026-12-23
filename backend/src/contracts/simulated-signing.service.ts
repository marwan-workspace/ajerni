import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createHmac, randomBytes, randomInt, randomUUID } from 'node:crypto';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { requireLocalSimulation } from '../supabase/local-simulated';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  ConfirmSimulatedSignatureDto,
  SimulatedSigningChallengeDto,
  SimulatedSigningStatusDto,
} from './dto/simulated-signing.dto';

const localMailpit = 'http://127.0.0.1:54324/api/v1/send';

@Injectable()
export class SimulatedSigningService {
  private readonly key = randomBytes(32);

  constructor(
    private readonly config: ConfigService,
    private readonly supabase: SupabaseService,
  ) {}

  private binding(user: AuthenticatedUser, contract: string, version: string) {
    return { p_contract: contract, p_version: version, p_actor: user.id };
  }

  async activate(
    user: AuthenticatedUser,
    contract: string,
    version: string,
    expectedSha256: string,
  ) {
    requireLocalSimulation(this.config, 'signing');
    const { error } = await this.supabase
      .getAdminClient()
      .rpc('activate_demo_tenancy', {
        ...this.binding(user, contract, version),
        p_sha256: expectedSha256,
      });
    if (error) throwDataApiError(error);
  }

  async prepareRenewal(
    user: AuthenticatedUser,
    contract: string,
    proposal: string,
  ) {
    requireLocalSimulation(this.config, 'signing');
    const { data: id, error } = await this.supabase
      .getAdminClient()
      .rpc('prepare_demo_renewal', {
        p_contract: contract,
        p_proposal: proposal,
        p_actor: user.id,
      });
    if (error || typeof id !== 'string') throwDataApiError(error);
    return { id };
  }

  private mac(challenge: string, code: string) {
    return createHmac('sha256', this.key)
      .update(challenge)
      .update(':')
      .update(code)
      .digest('hex');
  }

  async status(
    user: AuthenticatedUser,
    contract: string,
    version: string,
  ): Promise<SimulatedSigningStatusDto> {
    requireLocalSimulation(this.config, 'signing');
    const { data, error } = await this.supabase
      .getAdminClient()
      .rpc('read_demo_signing_status', this.binding(user, contract, version))
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as SimulatedSigningStatusDto;
  }

  async requestCode(
    user: AuthenticatedUser,
    contract: string,
    version: string,
    expectedSha256: string,
  ): Promise<SimulatedSigningChallengeDto> {
    requireLocalSimulation(this.config, 'signing');
    const { data, error: authError } = await this.supabase
      .getUserClient(user.accessToken)
      .auth.getUser(user.accessToken);
    if (authError)
      throw new ServiceUnavailableException('Unable to check the test account');
    const email = data.user?.email?.toLowerCase();
    if (
      data.user?.id !== user.id ||
      !data.user.email_confirmed_at ||
      !email ||
      !/^[a-z0-9._+-]+@example\.test$/.test(email)
    ) {
      throw new ForbiddenException(
        'A confirmed example.test account is required',
      );
    }

    const challengeId = randomUUID();
    const code = randomInt(1_000_000).toString().padStart(6, '0');
    const { error } = await this.supabase
      .getAdminClient()
      .rpc('issue_demo_signing_challenge', {
        ...this.binding(user, contract, version),
        p_sha256: expectedSha256,
        p_challenge: challengeId,
        p_mac: this.mac(challengeId, code),
      });
    if (error) throwDataApiError(error);
    await this.deliver(email, challengeId, code);
    return { challengeId };
  }

  async confirm(
    user: AuthenticatedUser,
    contract: string,
    version: string,
    input: ConfirmSimulatedSignatureDto,
  ): Promise<SimulatedSigningStatusDto> {
    requireLocalSimulation(this.config, 'signing');
    const { data, error } = await this.supabase
      .getAdminClient()
      .rpc('confirm_demo_signing_challenge', {
        ...this.binding(user, contract, version),
        p_sha256: input.expectedSha256,
        p_challenge: input.challengeId,
        p_mac: this.mac(input.challengeId.toLowerCase(), input.code),
        p_consent: input.consent,
      })
      .overrideTypes<unknown, { merge: false }>();
    if (error) throwDataApiError(error);
    if (data !== true)
      throw new BadRequestException('The signing code is invalid or expired');
    return this.status(user, contract, version);
  }

  private async deliver(email: string, challengeId: string, code: string) {
    try {
      const response = await fetch(localMailpit, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          From: { Email: 'signing@example.test' },
          To: [{ Email: email }],
          Subject: 'Ajerni agreement signing code',
          Text: 'Your signing code: ' + code + '\nThis signature is not legally binding.\nرمز التوقيع أعلاه صالح لخمس دقائق. التوقيع غير ملزم قانونيًا.\nRequest: ' + challengeId,
        }),
        redirect: 'error',
        signal: AbortSignal.timeout(3000),
      });
      if (!response.ok) throw new Error('Mailpit rejected the message');
    } catch {
      throw new ServiceUnavailableException(
        'The local test inbox is unavailable',
      );
    }
  }
}
