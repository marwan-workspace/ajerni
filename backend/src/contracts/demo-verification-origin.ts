export const defaultDemoVerificationBaseUrl = 'http://127.0.0.1:3000';

const documentIdPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function parseBaseUrl(value: string): URL {
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    throw new Error('Demo verification base URL must be an absolute URL');
  }
  if (
    !['http:', 'https:'].includes(url.protocol) ||
    !/^https?:\/\/[^/?#@\\\s]+\/?$/i.test(value) ||
    url.username ||
    url.password ||
    url.pathname !== '/' ||
    url.search ||
    url.hash
  ) {
    throw new Error(
      'Demo verification base URL must be an HTTP or HTTPS origin without credentials, path, query, or fragment',
    );
  }
  return url;
}

export function demoVerificationUrl(
  documentId: string,
  baseUrl = defaultDemoVerificationBaseUrl,
): string {
  if (!documentIdPattern.test(documentId)) {
    throw new Error('Demo document reference must be a UUID');
  }
  const base = parseBaseUrl(baseUrl);
  if (base.protocol === 'http:' && base.hostname !== '127.0.0.1') {
    throw new Error('Remote verification requires HTTPS');
  }
  return new URL(
    `/api/v1/demo-agreement-verification/${documentId}`,
    base,
  ).toString();
}

export function resolveDemoVerificationRuntime(env: NodeJS.ProcessEnv): {
  host: string;
  baseUrl: string;
} {
  const localSupabaseApi =
    env.NODE_ENV === 'development' && env.AJERNI_LOCAL_SUPABASE === 'true';
  const demoSigning = env.AJERNI_LOCAL_DEMO_SIGNING === 'true';
  const networkAccess = env.AJERNI_LOCAL_DEMO_NETWORK === 'true';

  if (networkAccess && (!localSupabaseApi || !demoSigning)) {
    throw new Error(
      'AJERNI_LOCAL_DEMO_NETWORK requires the disposable local Supabase project and demo signing to be enabled',
    );
  }

  if (!localSupabaseApi) {
    return { host: '0.0.0.0', baseUrl: defaultDemoVerificationBaseUrl };
  }
  if (!demoSigning) {
    return { host: '127.0.0.1', baseUrl: defaultDemoVerificationBaseUrl };
  }

  const local = 'http://127.0.0.1:' + (env.PORT ?? '3000');
  const base = parseBaseUrl(env.AJERNI_DEMO_VERIFICATION_BASE_URL ?? local);
  if (networkAccess) {
    if (
      base.protocol !== 'https:' ||
      base.port === '0' ||
      /^(?:127\.|0\.|localhost$|.*\.localhost$|\[::(?:1)?\]$)/i.test(
        base.hostname,
      )
    ) {
      throw new Error(
        'AJERNI_DEMO_VERIFICATION_BASE_URL requires a trusted HTTPS verifier',
      );
    }
  } else if (base.origin !== new URL(local).origin) {
    throw new Error(
      'Use the local API origin or enable AJERNI_LOCAL_DEMO_NETWORK with HTTPS',
    );
  }
  return { host: '127.0.0.1', baseUrl: base.origin };
}
