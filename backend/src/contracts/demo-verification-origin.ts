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
    url.protocol !== 'http:' ||
    url.username ||
    url.password ||
    url.pathname !== '/' ||
    url.search ||
    url.hash
  ) {
    throw new Error(
      'Demo verification base URL must be an HTTP origin without credentials, path, query, or fragment',
    );
  }
  return url;
}

function isPrivateLanIpv4(hostname: string): boolean {
  const parts = hostname.split('.').map(Number);
  if (
    parts.length !== 4 ||
    parts.some((part) => !Number.isInteger(part) || part < 0 || part > 255)
  ) {
    return false;
  }
  return (
    parts[0] === 10 ||
    (parts[0] === 172 && parts[1] >= 16 && parts[1] <= 31) ||
    (parts[0] === 192 && parts[1] === 168)
  );
}

function isLoopbackHost(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/^\[|\]$/g, '');
  return (
    host === 'localhost' ||
    host.endsWith('.localhost') ||
    host === '::1' ||
    host.startsWith('127.')
  );
}

export function demoVerificationUrl(
  documentId: string,
  baseUrl = defaultDemoVerificationBaseUrl,
): string {
  if (!documentIdPattern.test(documentId)) {
    throw new Error('Demo document reference must be a UUID');
  }
  const base = parseBaseUrl(baseUrl);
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

  const configuredBase = env.AJERNI_DEMO_VERIFICATION_BASE_URL;
  const parsedBase = configuredBase ? parseBaseUrl(configuredBase) : undefined;
  const baseUrl = parsedBase?.origin ?? defaultDemoVerificationBaseUrl;
  const baseHost = new URL(baseUrl).hostname;

  if (networkAccess && (!configuredBase || !isPrivateLanIpv4(baseHost))) {
    throw new Error(
      'Set AJERNI_DEMO_VERIFICATION_BASE_URL to this computer’s private LAN IPv4 origin before enabling AJERNI_LOCAL_DEMO_NETWORK',
    );
  }
  if (!networkAccess && configuredBase && !isLoopbackHost(baseHost)) {
    throw new Error(
      'A non-loopback demo verification origin requires AJERNI_LOCAL_DEMO_NETWORK=true and a private LAN IPv4 address',
    );
  }
  if (
    networkAccess &&
    (!parsedBase?.port || Number(parsedBase.port) !== Number(env.PORT ?? 3000))
  ) {
    throw new Error(
      'AJERNI_DEMO_VERIFICATION_BASE_URL must use the same explicit port as the local API',
    );
  }

  return {
    host: networkAccess ? baseHost : '127.0.0.1',
    baseUrl,
  };
}
