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

  it('uses an explicitly configured reachable origin for a phone scan', () => {
    expect(demoVerificationUrl(synthetic.id, 'http://192.168.1.42:3000')).toBe(
      'http://192.168.1.42:3000/api/v1/demo-agreement-verification/' +
        synthetic.id,
    );
  });

  it('keeps the local demo API loopback-only unless LAN access is explicit', () => {
    expect(
      resolveDemoVerificationRuntime({
        NODE_ENV: 'development',
        AJERNI_LOCAL_SUPABASE: 'true',
      }).host,
    ).toBe('127.0.0.1');
    expect(
      resolveDemoVerificationRuntime({
        NODE_ENV: 'development',
        AJERNI_LOCAL_SUPABASE: 'true',
        AJERNI_LOCAL_DEMO_SIGNING: 'true',
      }),
    ).toEqual({
      host: '127.0.0.1',
      baseUrl: 'http://127.0.0.1:3000',
    });
    expect(
      resolveDemoVerificationRuntime({
        NODE_ENV: 'development',
        AJERNI_LOCAL_SUPABASE: 'true',
        AJERNI_LOCAL_DEMO_SIGNING: 'true',
        AJERNI_LOCAL_DEMO_NETWORK: 'true',
        AJERNI_DEMO_VERIFICATION_BASE_URL: 'http://192.168.1.42:3000',
      }).host,
    ).toBe('192.168.1.42');
  });

  it('rejects unsafe or unreachable LAN-demo configuration', () => {
    expect(() =>
      demoVerificationUrl(synthetic.id, 'javascript:alert(1)'),
    ).toThrow();
    expect(() =>
      demoVerificationUrl(synthetic.id, 'http://user:pass@host:3000'),
    ).toThrow();
    expect(() =>
      demoVerificationUrl(synthetic.id, 'http://192.168.1.42:3000/path'),
    ).toThrow();
    expect(() =>
      demoVerificationUrl(synthetic.id, 'https://192.168.1.42:3000'),
    ).toThrow();
    expect(() =>
      resolveDemoVerificationRuntime({
        NODE_ENV: 'development',
        AJERNI_LOCAL_SUPABASE: 'true',
        AJERNI_LOCAL_DEMO_SIGNING: 'true',
        AJERNI_LOCAL_DEMO_NETWORK: 'true',
      }),
    ).toThrow('AJERNI_DEMO_VERIFICATION_BASE_URL');
    expect(() =>
      resolveDemoVerificationRuntime({
        NODE_ENV: 'development',
        AJERNI_LOCAL_SUPABASE: 'true',
        AJERNI_LOCAL_DEMO_SIGNING: 'true',
        AJERNI_LOCAL_DEMO_NETWORK: 'true',
        AJERNI_DEMO_VERIFICATION_BASE_URL: 'http://127.0.0.1:3000',
      }),
    ).toThrow('private LAN IPv4 origin');
    expect(() =>
      resolveDemoVerificationRuntime({
        NODE_ENV: 'development',
        AJERNI_LOCAL_SUPABASE: 'true',
        AJERNI_LOCAL_DEMO_SIGNING: 'true',
        AJERNI_LOCAL_DEMO_NETWORK: 'true',
        AJERNI_DEMO_VERIFICATION_BASE_URL: 'http://192.168.1.42:3001',
      }),
    ).toThrow('same explicit port');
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
