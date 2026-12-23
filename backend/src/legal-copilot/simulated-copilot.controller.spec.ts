import { ConfigService } from '@nestjs/config';
import { NotFoundException } from '@nestjs/common';
import { simulatedPassages } from './simulated-handbook';
import { SimulatedCopilotController } from './simulated-copilot.controller';

const env = {
  NODE_ENV: 'development',
  AJERNI_LOCAL_SUPABASE: 'true',
  SUPABASE_URL: 'http://127.0.0.1:54321',
};
describe('fictional handbook', () => {
  const controller = new SimulatedCopilotController(new ConfigService(env));
  it('matches bilingual section citations with local fixtures only', async () => {
    expect(
      await controller.lookup({ language: 'ar', question: 'ما هو طلب الصيانة؟' }),
    ).toMatchObject({
      synthetic: true,
      status: 'matched',
      source: { section: 'B', version: 'fixture-1' },
    });
    expect(
      await controller.lookup({ language: 'en', question: 'agreement version' }),
    ).toMatchObject({
      synthetic: true,
      status: 'matched',
      source: { section: 'C', sourceId: 'fictional-demo-handbook' },
    });
  });
  it('abstains for unknown topics', async () => {
    expect(
      await controller.lookup({ language: 'en', question: 'May I evict someone?' }),
    ).toEqual({ synthetic: true, status: 'insufficient_evidence' });
  });
  it.each([
    ['en', 'How do I get my rent receipt?', 'A'],
    ['ar', 'أين إيصال الإيجار؟', 'A'],
    ['en', 'Where is my maintenance request?', 'B'],
    ['ar', 'ما رقم طلب الصيانة؟', 'B'],
    ['en', 'Which agreement version?', 'C'],
    ['ar', 'أين نسخة العقد؟', 'C'],
  ] as const)(
    'quotes the requested language and edition for %s %s',
    async (language, question, section) => {
      const passage = simulatedPassages.find(
        (p) => p.section === section && p.language === language,
      );
      expect(passage).toBeDefined();
      expect(await controller.lookup({ language, question })).toEqual({
        synthetic: true,
        status: 'matched',
        source: {
          sourceId: 'fictional-demo-handbook',
          version: 'fixture-1',
          section,
          excerpt: passage!.excerpt,
        },
      });
    },
  );
  it.each([
    ['en', 'rent receipt maintenance request'],
    ['ar', 'إيصال الإيجار طلب الصيانة'],
    ['ar', 'agreement version'],
    ['en', 'نسخة العقد'],
    ['ar', 'من يدفع الضرائب؟'],
    ['en', 'What is my tax rate?'],
  ] as const)(
    'withholds citations for tied, wrong-language or unsupported input %s %s',
    async (language, question) => {
      expect(await controller.lookup({ language, question })).toEqual({
        synthetic: true,
        status: 'insufficient_evidence',
      });
    },
  );
  it.each([
    { NODE_ENV: 'production' },
    { AJERNI_LOCAL_SUPABASE: 'false' },
    { SUPABASE_URL: 'https://example.supabase.co' },
  ])('refuses non-disposable configuration %j', async (changes) => {
    const controller = new SimulatedCopilotController(
      new ConfigService({ ...env, ...changes }),
    );
    await expect(
      controller.lookup({ language: 'en', question: 'rent receipt' }),
    ).rejects.toThrow(NotFoundException);
  });
});
