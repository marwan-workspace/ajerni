import {
  CanActivate,
  ExecutionContext,
  Injectable,
  OnModuleInit,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { isUUID } from 'class-validator';
import type { FastifyRequest } from 'fastify';

export type AuthenticatedUser = { id: string; accessToken: string };
export type AuthenticatedRequest = FastifyRequest & { user: AuthenticatedUser };

async function createVerifier(issuer: string) {
  const { createRemoteJWKSet, customFetch, errors, jwtVerify } =
    await import('jose');
  const jwks = createRemoteJWKSet(new URL(`${issuer}/.well-known/jwks.json`), {
    timeoutDuration: 3_000,
    [customFetch]: async (url: string, options?: RequestInit) => {
      try {
        const response = await fetch(url, options);
        if (!response.ok) {
          throw new Error('JWKS request failed');
        }
        return response;
      } catch {
        throw new ServiceUnavailableException('Authentication is unavailable');
      }
    },
  });

  return async (token: string) => {
    try {
      const { payload } = await jwtVerify(token, jwks, {
        issuer,
        audience: 'authenticated',
        algorithms: ['ES256', 'RS256'],
        requiredClaims: ['sub', 'exp'],
      });
      if (
        !payload.sub ||
        !isUUID(payload.sub) ||
        payload.role !== 'authenticated'
      ) {
        throw new UnauthorizedException('Invalid session');
      }
      return payload.sub;
    } catch (error) {
      if (
        error instanceof ServiceUnavailableException ||
        error instanceof errors.JWKSTimeout ||
        error instanceof errors.JWKSInvalid
      ) {
        throw new ServiceUnavailableException('Authentication is unavailable');
      }
      if (
        error instanceof UnauthorizedException ||
        error instanceof errors.JOSEError
      ) {
        throw new UnauthorizedException('Invalid or expired session');
      }
      throw error;
    }
  };
}

@Injectable()
export class SupabaseAuthGuard implements CanActivate, OnModuleInit {
  private verify!: Awaited<ReturnType<typeof createVerifier>>;

  constructor(private readonly config: ConfigService) {}

  async onModuleInit() {
    const url = new URL(this.config.getOrThrow<string>('SUPABASE_URL'));
    if (
      url.protocol !== 'https:' ||
      url.pathname !== '/' ||
      url.username ||
      url.password ||
      url.search ||
      url.hash
    ) {
      throw new Error('SUPABASE_URL must be an HTTPS project origin');
    }
    this.verify = await createVerifier(`${url.origin}/auth/v1`);
  }

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context
      .switchToHttp()
      .getRequest<FastifyRequest & { user?: AuthenticatedUser }>();
    const token = /^Bearer ([^\s,]+)$/i.exec(
      request.headers.authorization ?? '',
    )?.[1];
    if (!token) {
      throw new UnauthorizedException('A Bearer token is required');
    }
    request.user = { id: await this.verify(token), accessToken: token };
    return true;
  }
}
