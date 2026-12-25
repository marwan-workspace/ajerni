import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Post,
  ServiceUnavailableException,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { localComparables, rangesFor } from './comparables';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { SupabaseService } from '../supabase/supabase.service';
import {
  availableAreas,
  Estimate,
  MarketArea,
  MarketInput,
  predict,
} from './property-valuation';

@ApiTags('Amman apartment asking prices')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('valuation')
export class ValuationController {
  private readonly comparisons = localComparables(process.env);
  private readonly sales = localComparables(process.env, 'sales.json');
  constructor(private readonly supabase: SupabaseService) {}
  private async load(): Promise<unknown> {
    // Only the server may read coefficients. No client-supplied filters reach this RPC.
    const { data, error } = await this.supabase
      .getAdminClient()
      .rpc('ajerni_market_snapshot');
    if (error) throw new ServiceUnavailableException();
    return data;
  }
  @Get('areas')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: MarketArea, isArray: true })
  async areas() {
    return availableAreas(await this.load());
  }
  @Post('estimate')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: Estimate })
  async estimate(@Body() input: MarketInput) {
    const estimate = predict(await this.load(), input, this.sales);
    if (estimate.status === 'benchmark') {
      const rows = rangesFor(this.comparisons, input);
      if (rows.length) estimate.comparables = rows;
    }
    return estimate;
  }
}
