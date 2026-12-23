import type { Passage } from '../../scripts/gp1-ai/legal-copilot-fixture.mjs';

// Local editorial fixtures only. Section boundaries are the citation boundaries.
const handbook = {
  sourceId: 'fictional-demo-handbook',
  version: 'fixture-1',
  synthetic: true,
  sections: {
    A: {
      en: 'A sample rent receipt appears in the simulated ledger after the mock confirmation.',
      ar: 'يظهر إيصال الإيجار التجريبي في السجل بعد التأكيد التجريبي.',
    },
    B: {
      en: 'A synthetic maintenance request uses a sample reference number.',
      ar: 'يحمل طلب الصيانة التجريبي رقماً مرجعياً افتراضياً.',
    },
    C: {
      en: 'Both participants review the same agreement version before simulated signing.',
      ar: 'يراجع الطرفان نسخة العقد نفسها قبل التوقيع التجريبي.',
    },
  },
} as const;

export const simulatedPassages: Passage[] = Object.entries(
  handbook.sections,
).flatMap(([section, text]) =>
  (['ar', 'en'] as const).map((language) => ({
    sourceId: handbook.sourceId,
    version: handbook.version,
    synthetic: handbook.synthetic,
    language,
    section,
    excerpt: text[language].normalize('NFC').trim(),
  })),
);
