import { createHash, webcrypto } from 'node:crypto';
import { runInNewContext } from 'node:vm';
import { PDFDocument } from 'pdf-lib';
import { renderDemoDocumentVerifier } from './demo-document-verifier';
import {
  demoVerificationUrl,
  resolveDemoVerificationRuntime,
} from './demo-verification-origin';
import {
  renderDemoAgreementPdf,
  type ReservedDemoDocument,
} from './render-demo-agreement-pdf';

const synthetic: ReservedDemoDocument = {
  id: 'f75651f5-3650-4b3b-aafd-7d161d52d069',
  snapshot: {
    version: 2,
    propertyId: 'synthetic-property-ref',
    lessorId: 'synthetic-lessor-ref',
    tenantId: 'synthetic-tenant-ref',
    monthlyRentJod: '347.500',
    startsOn: '2027-04-01',
    endsOn: '2027-07-01',
    agreementPreview: {
      templateId: 'residential-rental-demo-v1',
      sections: [
        {
          en: { title: 'Utilities', body: 'Read both meters at handover.' },
          ar: { title: 'الفواتير', body: 'سجّل قراءتي العدّادين عند التسليم.' },
        },
      ],
    },
  },
  lessorSignedAt: '2027-02-01T09:00:00Z',
  tenantSignedAt: '2027-02-01T10:00:00Z',
};

describe('issued demo agreement', () => {
  it('renders two bilingual pages and binds the QR only to the document reference', async () => {
    const bytes = await renderDemoAgreementPdf(synthetic);
    const pdf = await PDFDocument.load(bytes);
    expect(pdf.getPageCount()).toBe(2);
    expect(demoVerificationUrl(synthetic.id)).toBe(
      'http://127.0.0.1:3000/api/v1/demo-agreement-verification/' +
        synthetic.id,
    );
  });

  const localDemo = {
    NODE_ENV: 'development',
    AJERNI_LOCAL_SUPABASE: 'true',
    AJERNI_LOCAL_DEMO_SIGNING: 'true',
  };
  const remote = { ...localDemo, AJERNI_LOCAL_DEMO_NETWORK: 'true' };
  it('advertises only the secure verifier while the API stays on loopback', async () => {
    const origin = 'https://verify.example.test:8443';
    const runtime = resolveDemoVerificationRuntime({
      ...remote,
      AJERNI_DEMO_VERIFICATION_BASE_URL: origin + '/',
    });
    expect(runtime).toEqual({ host: '127.0.0.1', baseUrl: origin });
    expect(demoVerificationUrl(synthetic.id, runtime.baseUrl)).toBe(
      origin + '/api/v1/demo-agreement-verification/' + synthetic.id,
    );
    expect(
      (
        await PDFDocument.load(await renderDemoAgreementPdf(synthetic, origin))
      ).getPageCount(),
    ).toBe(2);
  });
  it('preserves loopback, actual port and the signing gate', () => {
    expect(
      resolveDemoVerificationRuntime({ ...localDemo, PORT: '3210' }),
    ).toEqual({ host: '127.0.0.1', baseUrl: 'http://127.0.0.1:3210' });
    expect(
      resolveDemoVerificationRuntime({
        ...localDemo,
        AJERNI_LOCAL_DEMO_SIGNING: 'false',
      }).host,
    ).toBe('127.0.0.1');
    expect(() =>
      resolveDemoVerificationRuntime({ ...remote, NODE_ENV: 'production' }),
    ).toThrow();
    expect(() =>
      resolveDemoVerificationRuntime({
        ...localDemo,
        AJERNI_DEMO_VERIFICATION_BASE_URL: 'https://verify.example.test',
      }),
    ).toThrow();
    expect(() => demoVerificationUrl('../private')).toThrow();
  });
  it.each([
    undefined,
    'http://192.168.1.42:3000',
    'http://127.0.0.1:3000',
    'https://localhost',
    'https://user:pass@host',
    'https://host/path',
    'https://host?secret',
    'https://host#ref',
    'javascript:alert(1)',
  ])('rejects invalid phone origin %s', (origin) => {
    expect(() =>
      resolveDemoVerificationRuntime({
        ...remote,
        AJERNI_DEMO_VERIFICATION_BASE_URL: origin,
      }),
    ).toThrow();
  });
  it('compares selected bytes locally without exposing contract data', async () => {
    const original = new File(['exact issued PDF bytes'], 'demo.pdf');
    const changed = new File(['different PDF bytes'], 'demo.pdf');
    const digest = createHash('sha256')
      .update(Buffer.from(await original.arrayBuffer()))
      .digest('hex');
    const html = renderDemoDocumentVerifier(digest);
    expect(html).toContain(digest);
    expect(html).not.toContain(synthetic.snapshot.tenantId);
    const script = /<script>([\s\S]+)<\/script>/.exec(html)?.[1];
    if (!script) throw new Error('Missing verifier script');

    let submit:
      ((event: { preventDefault(): void }) => Promise<void>) | undefined;
    const result = { textContent: '' };
    const field = { files: [original] };
    runInNewContext(script, {
      crypto: webcrypto,
      document: {
        querySelector: (selector: string) => {
          if (selector === '#result') return result;
          if (selector === '#document') return field;
          return {
            dataset: { digest },
            addEventListener: (_event: string, callback: typeof submit) => {
              submit = callback;
            },
          };
        },
      },
    });
    if (!submit) throw new Error('Verifier did not register its submit action');
    await submit({ preventDefault: () => {} });
    expect(result.textContent).toContain('Match.');
    field.files = [changed];
    await submit({ preventDefault: () => {} });
    expect(result.textContent).toContain('No match.');
  });
});
