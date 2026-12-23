import { test } from 'node:test';
import assert from 'node:assert/strict';
import { lookupSyntheticSource } from './legal-copilot-fixture.mjs';

const passages = [
  {
    sourceId: 'fictional-demo-handbook',
    version: 'fixture-1',
    section: 'Example A',
    language: 'en',
    excerpt:
      'A sample rent receipt appears in the simulated ledger after the mock confirmation.',
    synthetic: true,
  },
  {
    sourceId: 'fictional-demo-handbook',
    version: 'fixture-1',
    section: 'Example B',
    language: 'en',
    excerpt: 'A synthetic maintenance request uses a sample reference number.',
    synthetic: true,
  },
  {
    sourceId: 'fictional-demo-handbook',
    version: 'fixture-1',
    section: 'Example A AR',
    language: 'ar',
    excerpt: 'يظهر إيصال الإيجار التجريبي في السجل بعد التأكيد التجريبي.',
    synthetic: true,
  },
];

test('cites the exact synthetic passage and its edition for a supported English query', () => {
  const { sourceId, version, section, excerpt } = passages[0];
  assert.deepEqual(
    lookupSyntheticSource(passages, 'en', 'Where can I see my rent receipt?'),
    {
      status: 'matched',
      source: { sourceId, version, section, excerpt },
    },
  );
});

test('matches Arabic text with diacritics', () => {
  const result = lookupSyntheticSource(
    passages,
    'ar',
    'أين يظهر إيصالُ الإيجار؟',
  );
  assert.equal(result.source.section, 'Example A AR');
});

test('abstains for unsupported, wrong-language, and ambiguous requests', () => {
  const abstained = { status: 'insufficient_evidence' };
  assert.deepEqual(
    lookupSyntheticSource(passages, 'en', 'Can I terminate an actual lease?'),
    abstained,
  );
  assert.deepEqual(
    lookupSyntheticSource(passages, 'en', 'أين يظهر إيصال الإيجار؟'),
    abstained,
  );
  assert.deepEqual(
    lookupSyntheticSource(
      [...passages, { ...passages[0], section: 'Ambiguous example' }],
      'en',
      'rent receipt',
    ),
    abstained,
  );
});

test('prevents the fixture runner from silently using a real document', () => {
  assert.throws(
    () =>
      lookupSyntheticSource(
        [{ ...passages[0], synthetic: false }],
        'en',
        'rent receipt',
      ),
    TypeError,
  );
  assert.throws(
    () => lookupSyntheticSource(passages, 'en', 'x'.repeat(241)),
    TypeError,
  );
});
