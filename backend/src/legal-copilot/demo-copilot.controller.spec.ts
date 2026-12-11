import { ConfigService } from '@nestjs/config';
import { NotFoundException } from '@nestjs/common';
import { DemoCopilotController } from './demo-copilot.controller';

const env = {
  NODE_ENV: 'development',
  AJERNI_LOCAL_SUPABASE: 'true',
  SUPABASE_URL: 'http://127.0.0.1:54321',
};
describe('fictional handbook', () => {
  const demo = new DemoCopilotController(new ConfigService(env));
  it('matches bilingual section citations with local fixtures only', async () => {
    expect(
      await demo.lookup({ language: 'ar', question: 'ما هو طلب الصيانة؟' }),
    ).toMatchObject({
      synthetic: true,
      status: 'matched',
      source: { section: 'B', version: 'fixture-1' },
    });
    expect(
      await demo.lookup({ language: 'en', question: 'agreement version' }),
    ).toMatchObject({
      synthetic: true,
      status: 'matched',
      source: { section: 'C', sourceId: 'fictional-demo-handbook' },
    });
  });
  it('abstains for unknown topics', async () => {
    expect(
      await demo.lookup({ language: 'en', question: 'May I evict someone?' }),
    ).toEqual({ synthetic: true, status: 'insufficient_evidence' });
  });
  it.each([
    { NODE_ENV: 'production' },
    { AJERNI_LOCAL_SUPABASE: 'false' },
    { SUPABASE_URL: 'https://example.supabase.co' },
  ])('refuses non-disposable configuration %j', async (changes) => {
    const controller = new DemoCopilotController(
      new ConfigService({ ...env, ...changes }),
    );
    await expect(
      controller.lookup({ language: 'en', question: 'rent receipt' }),
    ).rejects.toThrow(NotFoundException);
  });
});
