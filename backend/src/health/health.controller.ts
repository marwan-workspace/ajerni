import {
  Controller,
  Get,
  Header,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ApiOkResponse, ApiProperty } from '@nestjs/swagger';
import { SupabaseService } from '../supabase/supabase.service';

class Liveness {
  @ApiProperty({ enum: ['ok'] }) status!: 'ok';
  @ApiProperty({ enum: ['ajerni-api'] }) service!: 'ajerni-api';
  @ApiProperty({ format: 'date-time' }) timestamp!: string;
}
class Readiness {
  @ApiProperty({ enum: ['ready'] }) status!: 'ready';
}

const timeoutMs = 1500;
const probeIntervalMs = 2000;

@Controller('health')
export class HealthController {
  private pending?: Promise<boolean>;
  private last?: { ready: boolean; expires: number };

  constructor(private readonly supabase: SupabaseService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: Liveness, description: 'The API process is running.' })
  check(): Liveness {
    return {
      status: 'ok',
      service: 'ajerni-api',
      timestamp: new Date().toISOString(),
    };
  }

  @Get('ready')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({
    type: Readiness,
    description: 'The public listing data API responded successfully.',
  })
  async ready(): Promise<Readiness> {
    // Collapse concurrent requests and bound probe traffic per process, including outages.
    if (!this.last || performance.now() >= this.last.expires) {
      this.pending ??= this.probe().then((ready) => {
        this.last = { ready, expires: performance.now() + probeIntervalMs };
        this.pending = undefined;
        return ready;
      });
      await this.pending;
    }
    if (!this.last?.ready) throw new ServiceUnavailableException();
    return { status: 'ready' };
  }

  private async probe(): Promise<boolean> {
    const controller = new AbortController();
    let timer: ReturnType<typeof setTimeout> | undefined;
    // Keep the HTTP deadline even when an upstream transport ignores cancellation.
    const timeout = new Promise<false>((resolve) => {
      timer = setTimeout(() => {
        controller.abort();
        resolve(false);
      }, timeoutMs);
    });
    try {
      const query = this.supabase
        .getPublicClient()
        .from('properties')
        .select('id', { head: true })
        .limit(1)
        .abortSignal(controller.signal);
      const result = await Promise.race([query, timeout]);
      return (
        result !== false &&
        result.error === null &&
        (result.status === 200 || result.status === 206)
      );
    } catch {
      return false;
    } finally {
      clearTimeout(timer);
    }
  }
}
