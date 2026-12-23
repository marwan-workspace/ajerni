// Keep older mobile clients and already-issued PDF links on the same
// controllers and guards. Never redirect a request or rewrite query values.
const aliases = new Map([
  ['demo-agreement-verification', 'agreement-verification'],
  ['demo-identity', 'identity-checks'],
  ['demo-ownership', 'ownership-checks'],
  ['demo-copilot', 'sample-copilot'],
  ['demo-signing', 'signing'],
  ['demo-document', 'document'],
  ['demo-draft', 'renewal-draft'],
]);

export function normalizeRentalRoute(url: string): string {
  if (!url.startsWith('/api/v1/') || !url.includes('/demo-')) return url;
  const end = url.indexOf('?');
  const path = end < 0 ? url : url.slice(0, end);
  const parts = path.split('/');
  const index = parts[3] === 'contracts' ? 7 : 3;
  const key = parts[index];
  const replacement = aliases.get(key);
  if (!replacement) return url;
  if (index === 7) {
    const segment = key === 'demo-draft' ? 'renewal' : 'versions';
    if (parts[5] !== segment || !['demo-signing', 'demo-document', 'demo-draft'].includes(key)) return url;
  } else if (['demo-signing', 'demo-document', 'demo-draft'].includes(key)) {
    return url;
  }
  parts[index] = replacement;
  return parts.join('/') + url.slice(path.length);
}
