import {
  CanActivate,
  ExecutionContext,
  Injectable,
  OnModuleInit,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

@Injectable()
export class SupabaseAuthGuard implements CanActivate, OnModuleInit {
  private jwks!: unknown;
  private jwtVerifyFn!: (
    jwt: string,
    getKey: unknown,
    options?: { issuer?: string; audience?: string },
  ) => Promise<{ payload: Record<string, unknown> }>;
  private issuer!: string;

  constructor(private readonly config: ConfigService) {}

  async onModuleInit() {
    const supabaseUrl = this.config.getOrThrow<string>('SUPABASE_URL');
    this.issuer = `${supabaseUrl}/auth/v1`;

    const dynamicImport = new Function(
      'specifier',
      'return import(specifier)',
    ) as (specifier: string) => Promise<any>;

    const jose = await dynamicImport('jose');
    this.jwtVerifyFn = jose.jwtVerify;
    this.jwks = jose.createRemoteJWKSet(
      new URL(`${this.issuer}/.well-known/jwks.json`),
    );
  }

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest();
    const authHeader: string | undefined = request.headers?.authorization;

    if (!authHeader?.startsWith('Bearer ')) {
      throw new UnauthorizedException('Missing Bearer token');
    }

    const token = authHeader.slice(7).trim();

    try {
      const { payload } = await this.jwtVerifyFn(token, this.jwks, {
        issuer: this.issuer,
        audience: 'authenticated',
      });

      if (typeof payload.sub !== 'string' || !payload.sub) {
        throw new UnauthorizedException('Token missing subject');
      }

      request.user = {
        id: payload.sub,
        email: typeof payload.email === 'string' ? payload.email : undefined,
        accessToken: token,
      };
      return true;
    } catch {
      throw new UnauthorizedException('Invalid or expired Supabase token');
    }
  }
}