import { normalizeRentalRoute } from './rental-route';

describe('existing rental clients', () => {
  it.each([
    ['demo-identity/me', 'identity-checks/me'],
    ['demo-ownership/reviews', 'ownership-checks/reviews'],
    ['demo-copilot/lookup', 'sample-copilot/lookup'],
    ['demo-agreement-verification/id', 'agreement-verification/id'],
    ['contracts/c/versions/v/demo-document/content', 'contracts/c/versions/v/document/content'],
    ['contracts/c/versions/v/demo-signing/confirm', 'contracts/c/versions/v/signing/confirm'],
    ['contracts/c/renewal/r/demo-draft', 'contracts/c/renewal/r/renewal-draft'],
  ])('maps %s and preserves query data', (old, current) => {
    const query = '?next=/demo-identity/me';
    expect(normalizeRentalRoute('/api/v1/' + old + query)).toBe('/api/v1/' + current + query);
  });
  it.each(['/api/v1/properties/demo-document', '/api/v1/demo-identity-other', '/api/v1/contracts/c/versions/v/demo-draft', '/api/v1/properties?q=/demo-identity/me', '/else/demo-identity'])('leaves %s intact', (path) => {
    expect(normalizeRentalRoute(path)).toBe(path);
  });
});
